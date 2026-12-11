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

    signal liveMessageArrived
    readonly property int arrivalHighlightDuration: 4000
    readonly property bool centerVisible: panel.isVisible
    property var pendingArrivals: new Map()

    property bool connected: false
    property bool hasNewMessages: false
    property string connectionStatus: "Not configured"
    readonly property bool configured: Boolean(String(pluginData.GOTIFY_CLIENT_TOKEN ?? "").trim())
    property bool testing: false
    property bool probePending: false
    property string trialSocketError: ""
    property string requestError: ""
    property var applications: []
    property var icons: ({})
    property var pendingIcons: ({})
    property var messages: []
    property bool historyReady: false
    property bool historyBusy: false
    property bool deleting: false
    property bool hasMore: true
    readonly property bool viewing: panel.isVisible && (!preview || panelHover.hovered || panel.loadedItem?.engaged === true)

    readonly property string position: pluginData.NOTIFICATION_CENTER_POSITION === "left" ? "left" : "right"
    readonly property int appIconSourceSize: Math.max(1, Math.ceil(Theme.iconSizeLarge * CompositorService.getScreenScale(panel.modelData)))
    property string observedUrl: ""
    property string observedToken: ""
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
    property bool pointerVisited: false
    readonly property bool transparentBackground: pluginData.NOTIFICATION_CENTER_BACKGROUND === "transparent"

    onPluginDataChanged: Qt.callLater(applySettings)
    onViewingChanged: acknowledge()
    onHistoryReadyChanged: acknowledge()

    function applySettings() {
        const url = String(pluginData.GOTIFY_URL ?? "").trim().replace(/\/+$/, "");
        const token = String(pluginData.GOTIFY_CLIENT_TOKEN ?? "").trim();
        if (url === observedUrl && token === observedToken)
            return;
        observedUrl = url;
        observedToken = token;
        if (url === baseUrl && token === clientToken)
            return;

        resetConnection(url, token);
        const error = inputError(url, token);
        if (error) {
            connectionStatus = token ? error : "Not configured";
            return;
        }
        connectStream();
    }

    function resetConnection(url, token) {
        testing = false;
        probePending = false;
        trialSocketError = "";
        retry.stop();
        syncRetry.stop();
        deleteSlideTimer.stop();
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
        resetHistory();
    }

    function inputError(url, token) {
        if (!url)
            return "Enter the Gotify server URL.";
        const match = /^https?:\/\/(?:\[[0-9a-f:.]+\]|[a-z0-9.-]+)(?::([0-9]+))?(?:\/[^\s?#\\]*)?$/i.exec(url);
        if (!match || (match[1] && (+match[1] < 1 || +match[1] > 65535)))
            return "Enter a valid HTTP or HTTPS URL without credentials, a query, or a fragment.";
        if (!token)
            return "Enter a Gotify client token.";
        if (/[^\x21-\x7e]/.test(token))
            return "The client token contains invalid characters. Copy it again from Gotify.";
        return "";
    }

    function testConfiguration(url, token) {
        if (testing || configured)
            return;
        url = url.trim().replace(/\/+$/, "");
        token = token.trim();
        const error = inputError(url, token);
        if (error) {
            connectionStatus = error;
            return;
        }
        resetConnection(url, token);
        testing = true;
        connectStream();
    }

    function revokeConfiguration() {
        if (!configured)
            return;
        resetConnection(baseUrl, "");
        dismissTimer.stop();
        leaveTimer.stop();
        if (panel.isVisible)
            panel.hide();
        pluginService.savePluginData(pluginId, "GOTIFY_CLIENT_TOKEN", "");
        connectionStatus = "Not configured";
    }

    function checkTrial() {
        if (probePending)
            return;
        probePending = true;
        request("GET", "/message?limit=1", (status, data, timedOut) => {
            probePending = false;
            let error = "";
            if (status === 401 || status === 403)
                error = "Client token rejected. Check that it is a Gotify client token, not an application token.";
            else if (status === 429)
                error = "The server is rate limiting requests. Wait before trying again.";
            else if (status >= 500)
                error = "The server or its proxy returned HTTP %1. Check the server and try again.".arg(status);
            else if (status === 0)
                error = trialSocketError || (timedOut ? "The Gotify API request timed out. Check the server or proxy." : "Could not reach Gotify. Check the URL, network, and proxy.");
            else if (status < 200 || status >= 300 || !page(data))
                error = "The URL did not return a valid Gotify API response. Check the server URL and subpath.";
            else if (socket?.status !== WebSocket.Open)
                error = trialSocketError || "The Gotify API works, but the WebSocket could not connect. Check proxy upgrade settings.";

            if (error) {
                resetConnection(String(pluginData.GOTIFY_URL ?? "").trim().replace(/\/+$/, ""), "");
                connectionStatus = error;
                return;
            }
            pluginService.savePluginData(pluginId, "GOTIFY_URL", baseUrl);
            pluginService.savePluginData(pluginId, "GOTIFY_CLIENT_TOKEN", clientToken);
            testing = false;
            startSession();
        }, true);
    }

    function socketDiagnostic(error) {
        if (/certificate|ssl|tls/i.test(error))
            return "TLS validation failed. Check the HTTPS certificate and hostname.";
        if (/host not found|name resolution|unknown host/i.test(error))
            return "The server hostname could not be resolved. Check the URL and DNS.";
        if (/refused/i.test(error))
            return "Connection refused. Check the server address, port, and availability.";
        return "";
    }

    function startSession() {
        connected = true;
        connectionStatus = "Connected";
        retryDelay = 1000;
        synchronize();
        refreshApplications();
        if (panel.isVisible && !historyReady)
            loadMore();
    }

    function connectStream() {
        connectionStatus = testing ? "Testing connection…" : "Connecting…";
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

    function streamFailed(diagnostic) {
        closeSocket();
        if (testing) {
            trialSocketError = diagnostic;
            checkTrial();
            return;
        }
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
                    if (root.testing)
                        root.checkTrial();
                    else
                        root.startSession();
                } else if (status === WebSocket.Error || status === WebSocket.Closed) {
                    root.streamFailed(root.socketDiagnostic(stream.errorString));
                }
            }
            onTextMessageReceived: message => {
                if (root.socket === stream && root.connected)
                    root.receive(message);
            }
        }
    }

    Timer { id: handshake; interval: 10000; onTriggered: root.streamFailed("The WebSocket timed out. Check the server and proxy upgrade settings.") }
    Timer { id: retry; onTriggered: root.connectStream() }
    Timer { id: syncRetry; interval: 5000; onTriggered: if (root.connected) root.synchronize() }

    function request(method, path, done, probe = false) {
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
            done(0, null, true);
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
            if (!probe && (status === 401 || status === 403))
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
        for (const message of incoming)
            merged.set(message.id, message);
        messages = Array.from(merged.values()).sort((a, b) => b.id - a.id);
    }

    function takeArrival(id) {
        const deadline = pendingArrivals.get(id) ?? 0;
        pendingArrivals.delete(id);
        return Math.max(0, deadline - Date.now());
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
        const isNew = !messages.some(existing => existing.id === message.id);
        if (isNew) {
            const now = Date.now();
            for (const [id, deadline] of pendingArrivals) {
                if (deadline <= now)
                    pendingArrivals.delete(id);
            }
            pendingArrivals.set(message.id, now + arrivalHighlightDuration);
        }
        merge([message]);
        if (!application(message.appid))
            refreshApplications();
        hasNewMessages = !viewing || !historyReady;
        AudioService.playNormalNotificationSound();
        if (!panel.isVisible) {
            const screen = CompositorService.getFocusedScreen();
            if (screen)
                showCenter(screen, true);
            else
                pendingArrivals.delete(message.id);
        } else if (!pointerVisited && !panelHover.hovered && !panel.loadedItem?.confirmationPath) {
            dismissTimer.restart();
        }
        if (isNew && panel.isVisible)
            liveMessageArrived();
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

    function resetHistory() {
        ++historyRevision;
        pendingArrivals.clear();
        messages = [];
        nextCursor = 0;
        hasMore = true;
        historyReady = false;
        historyBusy = false;
    }

    function loadMore() {
        if (historyBusy || !hasMore || deleting || !socket || !connected)
            return;
        const revision = historyRevision;
        const cursor = nextCursor;
        historyBusy = true;
        requestError = "";
        request("GET", "/message?limit=50&since=" + cursor, (status, data) => {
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
            sourceSize: Qt.size(root.appIconSourceSize, root.appIconSourceSize)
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

    function deleteMessages(path, messageId) {
        if (deleting || !connected)
            return;
        deleting = true;
        requestError = "";
        request("DELETE", path, (status, data) => {
            if (status < 200 || status >= 300) {
                deleting = false;
                requestError = "Could not delete messages.";
                return;
            }
            if (messageId !== undefined) {
                const duration = panel.isVisible ? (panel.loadedItem?.slideDeletedCard(messageId) ?? 0) : 0;
                if (duration > 0) {
                    // Keep the row in the model until its exit finishes, even if the panel closes.
                    deleteSlideTimer.messageId = messageId;
                    deleteSlideTimer.interval = duration;
                    deleteSlideTimer.restart();
                } else {
                    finishMessageDeletion(messageId);
                }
                return;
            }
            deleting = false;
            resetHistory();
            loadMore();
            if (connected)
                synchronize();
        });
    }

    function finishMessageDeletion(messageId) {
        pendingArrivals.delete(messageId);
        messages = messages.filter(message => message.id !== messageId);
        deleting = false;
        if (historyBusy) {
            ++historyRevision;
            historyBusy = false;
            loadMore();
        }
        if (synchronizing && connected)
            synchronize();
    }

    Timer {
        id: deleteSlideTimer
        property var messageId
        onTriggered: root.finishMessageDeletion(messageId)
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
        pointerVisited = false;
        panel.show();
        refreshApplications();
        if (!historyReady)
            loadMore();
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

    function updateDismissal() {
        dismissTimer.stop();
        leaveTimer.stop();
        if (!panel.isVisible)
            return;
        if (panelHover.hovered)
            pointerVisited = true;
        if (panelHover.hovered || panel.loadedItem?.confirmationPath)
            return;
        if (pointerVisited)
            leaveTimer.restart();
        else
            dismissTimer.restart();
    }

    Timer {
        id: dismissTimer
        interval: SettingsData.notificationTimeoutNormal > 0 ? SettingsData.notificationTimeoutNormal : 5000
        onTriggered: if (!panelHover.hovered && !panel.loadedItem?.confirmationPath) panel.hide()
    }

    Timer {
        id: leaveTimer
        interval: 200
        onTriggered: if (!panelHover.hovered && !panel.loadedItem?.confirmationPath) panel.hide()
    }

    DSlideout {
        id: panel
        layerNamespace: "dms:plugins:gotify"
        triggerUsesOverlayLayer: true
        WlrLayershell.keyboardFocus: isVisible && (!root.preview || panelHover.hovered)
            && !ModalManager.currentModalsByScreen[modelData?.name ?? ""] ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        slideEdge: root.position
        customTransparency: root.transparentBackground ? 0 : -1

        HoverHandler {
            id: panelHover
            onHoveredChanged: root.updateDismissal()
        }

        onRevealed: {
            root.updateDismissal();
            if (root.preview)
                root.liveMessageArrived();
        }
        Binding on slideoutWidth {
            when: (panel.modelData?.width ?? 0) > 0 && (panel.modelData?.height ?? 0) > 0
            value: {
                const screen = panel.modelData;
                if (!screen)
                    return 0;
                const ultrawide = screen.width / screen.height >= 21 / 9;
                return Math.round(screen.width * (ultrawide ? 0.15 : 0.25));
            }
        }
        onAboutToHide: {
            root.pendingArrivals.clear();
            if (loadedItem)
                loadedItem.confirmationPath = "";
            dismissTimer.stop();
            leaveTimer.stop();
        }

        content: Component {
            GotifyCenter {
                daemon: root
                onCloseRequested: panel.hide()
                onConfirmationPathChanged: root.updateDismissal()
                onKeyboardActivity: {
                    if (panel.isVisible && !panelHover.hovered && !confirmationPath) {
                        leaveTimer.stop();
                        dismissTimer.restart();
                    }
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
