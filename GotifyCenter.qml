pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import qs.Common
import qs.DCommon.Widgets

FocusScope {
    id: root

    required property var daemon
    property string confirmationPath: ""
    property string confirmationLabel: ""
    readonly property bool hovered: presence.hovered
    readonly property bool engaged: hovered || Window.active || confirmationPath !== ""
    signal closeRequested
    signal keyboardActivity

    function formatMessageDateTime(timestamp) {
        const date = new Date(timestamp);
        if (isNaN(date.getTime()))
            return "";

        const locale = I18n.locale();
        let format = SettingsData.clockDateFormat || locale.dateFormat(Locale.ShortFormat);
        // Qt date patterns can quote literal text, including the letter y.
        let hasYear = false;
        format = format.replace(/'[^']*'|yyyy|yy/g, token => {
            if (token[0] === "'")
                return token;
            hasYear = true;
            return "yyyy";
        });
        if (!hasYear) {
            const numeric = format.match(/^(?:M{1,2}([/.\-])d{1,2}|d{1,2}([/.\-])M{1,2})$/);
            format += (numeric ? (numeric[1] || numeric[2]) : " ") + "yyyy";
        }
        return date.toLocaleDateString(locale, format) + " "
            + date.toLocaleTimeString(locale, SettingsData.getEffectiveTimeFormat());
    }

    function slideDeletedCard(messageId) {
        const index = root.daemon.messages.findIndex(message => message.id === messageId);
        history.forceLayout();
        const card = index >= 0 ? history.itemAtIndex(index) as MessageCard : null;
        return card?.message.id === messageId ? card.slideOut() : 0;
    }

    HoverHandler { id: presence }
    Keys.onShortcutOverride: root.keyboardActivity()
    Keys.onEscapePressed: {
        if (confirmationPath)
            confirmationPath = "";
        else
            closeRequested();
    }

    function isWebUrl(url) {
        return typeof url === "string" && /^https?:\/\/[^\s/?#@\\]+(?:[/?#][^\s\\]*)?$/i.test(url);
    }

    function openWebUrl(url) {
        if (isWebUrl(url))
            Qt.openUrlExternally(url);
    }

    function confirm(path, label) {
        confirmationLabel = label;
        confirmationPath = path;
        confirmation.reset();
    }

    Rectangle {
        id: header
        width: parent.width
        implicitHeight: headerRow.implicitHeight + Theme.spacingS * 2
        radius: Theme.cornerRadiusM
        color: Theme.cardSurface
        border.color: Theme.outlineVariant
        border.width: 1

        RowLayout {
            id: headerRow
            anchors.fill: parent
            anchors.leftMargin: Theme.spacingM
            anchors.rightMargin: Theme.spacingM
            anchors.topMargin: Theme.spacingS
            anchors.bottomMargin: Theme.spacingS
            spacing: Theme.spacingM

            Image {
                source: Qt.resolvedUrl("assets/gotify.svg")
                sourceSize.width: Math.ceil(width * Screen.devicePixelRatio)
                sourceSize.height: Math.ceil(height * Screen.devicePixelRatio)
                Layout.preferredWidth: Theme.iconSize
                Layout.preferredHeight: Theme.iconSize
                fillMode: Image.PreserveAspectFit
            }

            StyledText {
                Layout.fillWidth: true
                text: "Gotify Notification Center"
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeLarge
                font.weight: Theme.fontWeightMedium
                color: Theme.surfaceText
            }

            DActionButton {
                iconName: "close"
                iconSize: Theme.iconSize - 4
                iconColor: Theme.surfaceText
                Accessible.name: "Close"
                onClicked: root.closeRequested()
            }
        }
    }

    DConfirmDialogContent {
        id: confirmation
        anchors.top: header.bottom
        anchors.topMargin: Theme.spacingM
        width: parent.width
        visible: root.confirmationPath !== ""
        confirmTitle: root.confirmationLabel
        confirmMessage: "This permanently deletes the selected messages from the Gotify server."
        confirmButtonText: "Delete messages"
        danger: true
        onButtonActivated: button => {
            if (button === 1)
                root.daemon.deleteMessages(root.confirmationPath);
            root.confirmationPath = "";
        }
        onCancelled: root.confirmationPath = ""
    }

    ColumnLayout {
        anchors.top: header.bottom
        anchors.topMargin: Theme.spacingM
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        spacing: Theme.spacingM
        visible: !confirmation.visible

        DButton {
            Layout.fillWidth: true
            text: "Clear all"
            iconName: "delete"
            variant: "tonal"
            enabled: root.daemon.connected && !root.daemon.deleting
            onClicked: root.confirm("/message", text)
        }

        StyledText {
            Layout.fillWidth: true
            visible: !root.daemon.connected || root.daemon.requestError !== ""
            text: root.daemon.requestError || root.daemon.connectionStatus
            textFormat: Text.PlainText
            color: Theme.error
            wrapMode: Text.Wrap
        }

        DListView {
            id: history
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            fadeEdges: false
            rowFadeEnabled: false
            spacing: Theme.spacingM
            model: ScriptModel {
                values: root.daemon.messages
                objectProp: "id"
            }

            function showNewest() {
                if (!root.daemon.centerVisible)
                    return;
                forceLayout();
                positionViewAtBeginning();
            }

            Connections {
                target: root.daemon
                function onLiveMessageArrived() {
                    Qt.callLater(history.showNewest);
                }
            }
            footer: ColumnLayout {
                width: history.width
                spacing: Theme.spacingS

                StyledText {
                    Layout.topMargin: Theme.spacingM
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.daemon.historyBusy || (root.daemon.historyReady && !history.count)
                    text: root.daemon.historyBusy ? "Loading messages…" : "No messages"
                    color: Theme.surfaceTextSecondary
                }

                DButton {
                    Layout.topMargin: Theme.spacingM
                    Layout.alignment: Qt.AlignHCenter
                    text: root.daemon.requestError ? "Retry history" : "Load older messages"
                    variant: "tonal"
                    visible: root.daemon.connected && root.daemon.hasMore && !root.daemon.historyBusy
                    enabled: !root.daemon.deleting
                    onClicked: root.daemon.loadMore()
                }
            }

            delegate: MessageCard {}

            component MessageCard: Rectangle {
                id: card
                required property var modelData
                readonly property var message: modelData
                readonly property int priority: message.priority ?? 0
                readonly property bool panelVisible: root.daemon.centerVisible
                readonly property bool motionEnabled: !SettingsData.reduceMotion && Theme.popoutAnimationDuration > 0
                property real arrivalOffset: 0
                property real removalOffset: 0
                property real arrivalHighlight: 0
                property bool readyForArrival: false
                width: history.width
                implicitHeight: details.implicitHeight + Theme.spacingM * 2
                radius: Theme.cornerRadiusM
                color: cardHover.hovered ? Theme.surfaceContainerHigh : Theme.cardSurface
                border.color: Theme.outlineVariant
                border.width: 1

                transform: Translate {
                    x: card.removalOffset
                    y: card.arrivalOffset
                }

                function slideOut() {
                    if (!motionEnabled || width <= 0)
                        return 0;
                    removalSlide.to = root.daemon.position === "left" ? -width : width;
                    removalSlide.duration = Math.round(2 * Theme.popoutAnimationDuration);
                    removalSlide.start();
                    return removalSlide.duration;
                }

                NumberAnimation {
                    id: removalSlide
                    target: card
                    property: "removalOffset"
                    easing.type: Easing.InCubic
                }

                function clearArrivalEffect() {
                    arrivalSlide.stop();
                    arrivalAccent.stop();
                    arrivalOffset = 0;
                    arrivalHighlight = 0;
                }

                onPanelVisibleChanged: {
                    if (panelVisible)
                        startArrivalEffect();
                    else
                        clearArrivalEffect();
                }
                onMotionEnabledChanged: if (!motionEnabled && arrivalAccent.running) clearArrivalEffect()

                Component.onCompleted: {
                    readyForArrival = true;
                    startArrivalEffect();
                }

                function startArrivalEffect() {
                    if (!readyForArrival || !panelVisible)
                        return;
                    const remaining = root.daemon.takeArrival(message.id);
                    if (remaining <= 0)
                        return;
                    if (motionEnabled) {
                        arrivalOffset = -Theme.spacingXL;
                        arrivalSlide.duration = Math.min(remaining, Math.round(2 * Theme.popoutAnimationDuration));
                        arrivalSlide.start();
                    }
                    arrivalHighlight = 1;
                    accentFade.duration = motionEnabled ? Math.min(remaining, 1000) : 0;
                    accentHold.duration = remaining - accentFade.duration;
                    arrivalAccent.start();
                }

                NumberAnimation {
                    id: arrivalSlide
                    target: card
                    property: "arrivalOffset"
                    to: 0
                    easing.type: Easing.OutCubic
                }

                SequentialAnimation {
                    id: arrivalAccent
                    PauseAnimation { id: accentHold }
                    NumberAnimation {
                        id: accentFade
                        target: card
                        property: "arrivalHighlight"
                        to: 0
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: card.radius
                    visible: opacity > 0
                    opacity: card.arrivalHighlight * 0.35
                    color: Theme.surfaceContainerHighest
                }

                Rectangle {
                    anchors.fill: parent
                    radius: card.radius
                    visible: opacity > 0
                    opacity: card.arrivalHighlight
                    color: "transparent"
                    border.color: Theme.success
                    border.width: card.border.width

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: card.border.width
                        radius: Math.max(0, card.radius - anchors.margins)
                        visible: card.motionEnabled
                        color: "transparent"
                        opacity: 0.22
                        border.color: Theme.success
                        border.width: card.border.width
                    }
                }

                HoverHandler { id: cardHover }

                ColumnLayout {
                    id: details
                    x: Theme.spacingM
                    y: Theme.spacingM
                    width: parent.width - 2 * x
                    spacing: Theme.spacingS

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spacingS

                        Image {
                            source: root.daemon.iconSource(card.message.appid)
                            Layout.preferredWidth: Theme.iconSizeLarge
                            Layout.preferredHeight: Theme.iconSizeLarge
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            sourceSize: Qt.size(root.daemon.appIconSourceSize, root.daemon.appIconSourceSize)
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            StyledText {
                                Layout.fillWidth: true
                                text: root.daemon.application(card.message.appid)?.name ?? "Unknown application"
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.bold: true
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: root.formatMessageDateTime(card.message.date)
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.surfaceTextSecondary
                            }
                        }

                        DActionButton {
                            iconName: "delete"
                            Accessible.name: "Delete message"
                            enabled: root.daemon.connected && !root.daemon.deleting
                            onClicked: root.daemon.deleteMessages("/message/" + card.message.id, card.message.id)
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: card.priority > 0
                        text: "Priority %1".arg(card.priority)
                        color: card.priority >= 8 ? Theme.error : Theme.surfaceTextSecondary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: card.message.title ?? ""
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        font.bold: true
                    }

                    StyledText {
                        id: messageBody
                        Layout.fillWidth: true
                        text: card.message.message
                        textFormat: card.message.extras?.["client::display"]?.contentType === "text/markdown" ? Text.MarkdownText : Text.PlainText
                        wrapMode: Text.Wrap
                        linkColor: Theme.primary
                        onLinkActivated: url => root.openWebUrl(url)

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            cursorShape: root.isWebUrl(messageBody.hoveredLink) ? Qt.PointingHandCursor : Qt.ArrowCursor
                        }
                    }

                    Repeater {
                        model: {
                            const buttons = card.message.extras?.["client::action"]?.buttons;
                            const links = [];
                            for (const button of Array.from(buttons ?? [])) {
                                if (typeof button?.label === "string" && button.label.trim() && root.isWebUrl(button.http?.url))
                                    links.push({ label: button.label, url: button.http.url });
                            }
                            return links;
                        }

                        DButton {
                            required property var modelData
                            Layout.maximumWidth: details.width
                            maximumWidth: details.width
                            text: modelData.label
                            iconName: "open_in_new"
                            variant: "outlined"
                            onClicked: root.openWebUrl(modelData.url)
                        }
                    }
                }
            }
        }
    }
}
