import QtQuick
import QtWebSockets
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common
import qs.Services
import qs.Modules.Plugins
import qs.Widgets

PluginComponent {
    id: root

    property bool connected: false
    property bool hasNewMessages: false
    property string connectionStatus: "Not configured"
    property string requestError: ""
    property var applications: []
    property var icons: ({})
    property var pendingIcons: ({})
    property var messages: []
    property int applicationId: 0
    property bool historyReady: false
    property bool historyBusy: false
    property bool deleting: false
    property bool hasMore: true
    readonly property bool viewing: panel.isVisible && (!preview || panel.loadedItem?.engaged === true)

    property string baseUrl: ""
    property string clientToken: ""
    property var socket: null
    property var requests: []
    property int retryDelay: 1000
    property bool authRejected: false
    property var nextCursor: 0
    property int historyRevision: 0
    property int syncRevision: 0
    property bool synchronizing: false
    property var highWater: null
    property var recentLive: new Set()
    property var newestLive: 0
    property bool preview: false

    onPluginDataChanged: Qt.callLater(applySettings)
    onViewingChanged: acknowledge()
    onHistoryReadyChanged: acknowledge()

    function applySettings() {
        const url = String(pluginData.GOTIFY_URL ?? "").trim().replace(/\/+$/, "");
        const token = String(pluginData.GOTIFY_CLIENT_TOKEN ?? "").trim();
        if (url === baseUrl && token === clientToken)
            return;

        retry.stop();
        syncRetry.stop();
        closeSocket();
        for (const request of requests.slice())
            request.cancel();
        ++syncRevision;
        synchronizing = false;
        highWater = null;
        recentLive = new Set();
        newestLive = 0;
        hasNewMessages = false;
        authRejected = false;
        retryDelay = 1000;
        deleting = false;
        loadingApplications = false;
        requestError = "";
        if (panel.loadedItem)
            panel.loadedItem.confirmationPath = "";
        applications = [];
        for (const image of Object.values(pendingIcons).concat(Object.values(icons)))
            image.destroy();
        pendingIcons = {};
        icons = {};
        baseUrl = url;
        clientToken = token;
        resetHistory(0);

        if (!url || !token) {
            connectionStatus = "Enter a server URL and client token in Settings.";
            return;
        }
        const match = /^https?:\/\/(?:\[[0-9a-f:.]+\]|[a-z0-9.-]+)(?::([0-9]+))?(?:\/[^\s?#\\]*)?$/i.exec(url);
        if (!match || (match[1] && (+match[1] < 1 || +match[1] > 65535)) || /[^\x21-\x7e]/.test(token)) {
            connectionStatus = "Invalid server URL or client token.";
            return;
        }
        connectStream();
    }

    function connectStream() {
        connectionStatus = "Connecting…";
        socket = streamFactory.createObject(root, {
            url: baseUrl.replace(/^http/i, "ws") + "/stream?token=" + encodeURIComponent(clientToken)
        });
        handshake.restart();
        socket.active = true;
    }

    function closeSocket() {
        handshake.stop();
        connected = false;
        const previous = socket;
        socket = null;
        if (previous) {
            previous.active = false;
            previous.destroy();
        }
    }

    function reconnect() {
        if (!retry.running && !authRejected) {
            retry.interval = retryDelay;
            retryDelay = Math.min(retryDelay * 2, 60000);
            retry.start();
        }
    }

    function streamFailed() {
        closeSocket();
        ++syncRevision;
        synchronizing = false;
        connectionStatus = "Connection unavailable. Reconnecting…";
        // The QML socket does not expose the HTTP status of a rejected handshake.
        request("GET", "/message?limit=1", (status, data) => reconnect());
    }

    function rejectCredentials() {
        authRejected = true;
        retry.stop();
        closeSocket();
        ++syncRevision;
        synchronizing = false;
        connectionStatus = "Client token rejected. Check Gotify settings.";
    }

    Component {
        id: streamFactory

        WebSocket {
            id: stream

            onStatusChanged: status => {
                if (root.socket !== stream)
                    return;
                if (status === WebSocket.Open) {
                    handshake.stop();
                    root.connected = true;
                    root.connectionStatus = "Connected";
                    root.retryDelay = 1000;
                    root.synchronize();
                    root.refreshApplications();
                    if (panel.isVisible && !root.historyReady)
                        root.loadMore();
                } else if (status === WebSocket.Error || status === WebSocket.Closed) {
                    root.streamFailed();
                }
            }
            onTextMessageReceived: message => {
                if (root.socket === stream)
                    root.receive(message);
            }
        }
    }

    Timer { id: handshake; interval: 10000; onTriggered: root.streamFailed() }
    Timer { id: retry; onTriggered: root.connectStream() }
    Timer { id: syncRetry; interval: 5000; onTriggered: if (root.connected) root.synchronize() }

    function request(method, path, done) {
        const xhr = new XMLHttpRequest();
        const timer = deadline.createObject(root);
        const entry = { cancel: () => {
            cleanup();
            xhr.abort();
        } };
        function cleanup() {
            xhr.onreadystatechange = null;
            timer.stop();
            timer.destroy();
            root.requests.splice(root.requests.indexOf(entry), 1);
        }
        requests.push(entry);
        timer.triggered.connect(() => {
            entry.cancel();
            done(0, null);
        });
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            const status = xhr.status;
            let data = null;
            if (status >= 200 && status < 300 && method === "GET") {
                try { data = JSON.parse(xhr.responseText); } catch (_) {}
            }
            cleanup();
            if (status === 401 || status === 403)
                rejectCredentials();
            done(status, data);
        };
        xhr.open(method, baseUrl + path);
        xhr.setRequestHeader("X-Gotify-Key", clientToken);
        timer.start();
        xhr.send();
    }

    Component { id: deadline; Timer { interval: 12000 } }
    Component.onDestruction: {
        for (const request of requests.slice())
            request.cancel();
    }

    function validMessage(message) {
        return Number.isSafeInteger(message?.id) && message.id > 0 && Number.isSafeInteger(message.appid)
            && typeof message.message === "string" && typeof message.date === "string";
    }

    function page(data) {
        if (!Array.isArray(data?.messages) || !data.messages.every(validMessage) || !data.paging || (data.paging.next !== undefined && typeof data.paging.next !== "string"))
            return null;
        const next = data.paging.next ? data.paging.since : 0;
        if (!Number.isSafeInteger(next) || (data.paging.next && next <= 0))
            return null;
        return { messages: data.messages, next: next };
    }

    function merge(incoming) {
        const merged = new Map(messages.map(message => [message.id, message]));
        for (const message of incoming) {
            if (!applicationId || message.appid === applicationId)
                merged.set(message.id, message);
        }
        messages = Array.from(merged.values()).sort((a, b) => b.id - a.id);
    }

    function receive(raw) {
        let message;
        try { message = JSON.parse(raw); } catch (_) { return; }
        if (!validMessage(message) || recentLive.has(message.id))
            return;
        recentLive.add(message.id);
        if (recentLive.size > 256)
            recentLive.delete(recentLive.values().next().value);
        newestLive = Math.max(newestLive, message.id);
        if (!synchronizing && highWater !== null)
            highWater = Math.max(highWater, message.id);
        merge([message]);
        if (!application(message.appid))
            refreshApplications();
        hasNewMessages = !viewing || !historyReady;
        AudioService.playNormalNotificationSound();
        if (!panel.isVisible)
            showCenter(CompositorService.getFocusedScreen(), true);
        else if (preview && !panel.loadedItem?.engaged && SettingsData.notificationTimeoutNormal > 0)
            dismissTimer.restart();
    }

    function synchronize() {
        syncRetry.stop();
        const revision = ++syncRevision;
        const floor = highWater;
        let head = floor ?? 0;
        synchronizing = true;
        function fetch(cursor) {
            root.request("GET", "/message?limit=50&since=" + cursor, (status, data) => {
                if (revision !== root.syncRevision)
                    return;
                const result = root.page(data);
                if (!result || (cursor && result.next >= cursor)) {
                    if (root.connected)
                        syncRetry.restart();
                    return;
                }
                if (!cursor)
                    head = Math.max(head, result.messages[0]?.id ?? 0);
                if (root.historyReady || root.messages.length)
                    root.merge(result.messages.filter(message => message.id > floor));
                if (floor !== null && result.next > floor) {
                    fetch(result.next);
                } else {
                    root.highWater = Math.max(head, root.newestLive);
                    root.synchronizing = false;
                }
            });
        }
        fetch(0);
    }

    function resetHistory(filter) {
        ++historyRevision;
        applicationId = filter;
        messages = [];
        nextCursor = 0;
        hasMore = true;
        historyReady = false;
        historyBusy = false;
    }

    function messagePath() {
        return applicationId ? "/application/" + applicationId + "/message" : "/message";
    }

    function selectApplication(filter) {
        if (filter !== applicationId) {
            requestError = "";
            resetHistory(filter);
            loadMore();
        }
    }

    function loadMore() {
        if (historyBusy || !hasMore || deleting || !socket || !connected)
            return;
        const revision = historyRevision;
        const cursor = nextCursor;
        historyBusy = true;
        requestError = "";
        request("GET", messagePath() + "?limit=50&since=" + cursor, (status, data) => {
            if (revision !== historyRevision)
                return;
            historyBusy = false;
            const result = page(data);
            if (!result || (cursor && result.next >= cursor)) {
                requestError = "Could not load messages.";
                return;
            }
            merge(result.messages);
            nextCursor = result.next;
            hasMore = nextCursor > 0;
            historyReady = true;
        });
    }

    property bool loadingApplications: false

    function application(id) {
        return applications.find(app => app.id === id);
    }

    function iconSource(id) {
        return icons[id]?.source ?? Qt.resolvedUrl("assets/gotify.svg");
    }

    function refreshApplications() {
        if (loadingApplications || !connected)
            return;
        loadingApplications = true;
        request("GET", "/application", (status, data) => {
            loadingApplications = false;
            if (!Array.isArray(data) || !data.every(app => Number.isSafeInteger(app?.id) && typeof app.name === "string"))
                return;
            applications = data;
            if (applicationId && !application(applicationId))
                selectApplication(0);
            for (const id of Object.keys(icons).concat(Object.keys(pendingIcons))) {
                if (!application(Number(id)))
                    refreshIcon(id, "");
            }
            for (const app of data)
                refreshIcon(app.id, typeof app.image === "string" && /^image\/[a-z0-9_.-]+$/i.test(app.image) ? baseUrl + "/" + app.image : "");
        });
    }

    function refreshIcon(id, url) {
        const previous = pendingIcons[id];
        if (previous?.requestedUrl === url)
            return;
        if (previous) {
            delete pendingIcons[id];
            previous.destroy();
        }
        if (!url) {
            icons[id]?.destroy();
            const updated = Object.assign({}, icons);
            delete updated[id];
            icons = updated;
        } else if (icons[id]?.requestedUrl !== url) {
            const image = iconFactory.createObject(root, { requestedUrl: url, appId: id });
            pendingIcons[id] = image;
            image.source = url;
        }
    }

    Component {
        id: iconFactory

        Image {
            id: icon
            required property int appId
            required property string requestedUrl
            visible: false
            asynchronous: true
            sourceSize.width: 96
            sourceSize.height: 96
            onStatusChanged: {
                if (root.pendingIcons[appId] !== icon || (status !== Image.Ready && status !== Image.Error))
                    return;
                delete root.pendingIcons[appId];
                if (status === Image.Ready) {
                    root.icons[appId]?.destroy();
                    root.icons = Object.assign({}, root.icons, { [appId]: icon });
                } else {
                    destroy();
                }
            }
        }
    }

    function deleteMessages(path) {
        if (deleting || !connected)
            return;
        deleting = true;
        requestError = "";
        request("DELETE", path, (status, data) => {
            deleting = false;
            if (status < 200 || status >= 300) {
                requestError = "Could not delete messages.";
                return;
            }
            resetHistory(applicationId);
            loadMore();
            if (connected)
                synchronize();
        });
    }

    function acknowledge() {
        if (viewing && (historyReady || messages.length))
            hasNewMessages = false;
    }

    function showCenter(screen, automatic) {
        if (!screen)
            return;
        panel.modelData = screen;
        preview = automatic;
        panel.show();
        refreshApplications();
        if (!historyReady)
            loadMore();
        if (automatic && SettingsData.notificationTimeoutNormal > 0)
            dismissTimer.restart();
    }

    function toggleCenter(screen) {
        if (panel.isVisible)
            panel.hide();
        else
            showCenter(screen ?? CompositorService.getFocusedScreen(), false);
    }

    IpcHandler {
        target: "gotify"

        function toggle(): void {
            root.toggleCenter(CompositorService.getFocusedScreen());
        }
    }

    Timer {
        id: dismissTimer
        interval: SettingsData.notificationTimeoutNormal
        onTriggered: if (root.preview && !panel.loadedItem?.engaged) panel.hide()
    }

    DSlideout {
        id: panel
        title: "Gotify"
        layerNamespace: "dms:plugins:gotify"
        triggerUsesOverlayLayer: true
        WlrLayershell.keyboardFocus: isVisible && (!root.preview || loadedItem?.hovered)
            && !ModalManager.currentModalsByScreen[modelData?.name ?? ""] ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        slideEdge: [SettingsData.Position.Left, SettingsData.Position.LeftCenter].includes(SettingsData.notificationPopupPosition) ? "left" : "right"
        slideoutWidth: Math.min(480, modelData?.width ?? 480)
        onAboutToHide: {
            if (loadedItem)
                loadedItem.confirmationPath = "";
            dismissTimer.stop();
        }

        content: Component {
            GotifyCenter {
                daemon: root
                onCloseRequested: panel.hide()
                onEngagedChanged: {
                    if (!root.preview || !panel.isVisible)
                        return;
                    if (engaged)
                        dismissTimer.stop();
                    else if (SettingsData.notificationTimeoutNormal > 0)
                        dismissTimer.restart();
                }
            }
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (panel.modelData && !Quickshell.screens.some(screen => screen === panel.modelData)) {
                panel.hide();
                panel.modelData = null;
            }
        }
    }
}
