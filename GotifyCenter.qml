pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import qs.Common
import qs.DCommon.Widgets

FocusScope {
    id: root

    required property var daemon
    property string confirmationPath: ""
    property string confirmationLabel: ""
    readonly property bool hovered: presence.hovered
    readonly property bool engaged: hovered || Window.active || confirmationPath !== ""
    readonly property int arrivalDuration: 1000
    readonly property int arrivalFade: 650
    readonly property int arrivalEligibility: 350
    property var arrivalCandidates: new Map()
    property var arrivalEnds: new Map()
    signal closeRequested
    signal keyboardActivity

    function showArrivals(ids) {
        if (!history.visible || !history.atYBeginning)
            return;
        const now = Date.now();
        const candidates = new Map(Array.from(arrivalCandidates).filter(([, end]) => end > now));
        for (const id of ids)
            candidates.set(id, now + arrivalEligibility);
        arrivalCandidates = candidates;
        arrivalExpiry.restart();
    }

    function consumeArrival(id) {
        const now = Date.now();
        if ((arrivalCandidates.get(id) ?? 0) <= now)
            return;
        arrivalCandidates.delete(id);
        const next = new Map(Array.from(arrivalEnds).filter(([, end]) => end > now));
        next.set(id, now + arrivalDuration);
        arrivalEnds = next;
        arrivalExpiry.restart();
    }

    function clearArrivals() {
        arrivalExpiry.stop();
        arrivalCandidates = new Map();
        arrivalEnds = new Map();
    }

    Timer {
        id: arrivalExpiry
        interval: root.arrivalDuration + root.arrivalEligibility
        onTriggered: root.clearArrivals()
    }

    HoverHandler { id: presence }
    Keys.onShortcutOverride: root.keyboardActivity()
    Keys.onEscapePressed: {
        if (confirmationPath)
            confirmationPath = "";
        else
            closeRequested();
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
                text: "Gotify"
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

        ListView {
            id: history
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: Theme.spacingM
            model: root.daemon.messages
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

            delegate: Rectangle {
                id: card
                required property var modelData
                readonly property var message: modelData
                readonly property int priority: message.priority ?? 0
                width: history.width
                implicitHeight: details.implicitHeight + Theme.spacingM * 2
                radius: Theme.cornerRadiusM
                color: cardHover.hovered ? Theme.surfaceContainerHigh : Theme.cardSurface
                border.color: Theme.outlineVariant
                border.width: 1

                readonly property real arrivalEnd: root.arrivalEnds.get(message.id) ?? 0
                readonly property bool reduceMotion: SettingsData.reduceMotion || Theme.currentAnimationSpeed === SettingsData.AnimationSpeed.None

                readonly property bool arrivalEligible: root.arrivalCandidates.has(message.id) && visible && history.visible
                    && history.atYBeginning && y + height > history.contentY && y < history.contentY + history.height

                function tryArrival() {
                    if (arrivalEligible)
                        root.consumeArrival(message.id);
                }

                function updateArrival() {
                    pulse.stop();
                    const remaining = Math.max(0, arrivalEnd - Date.now());
                    accent.opacity = remaining ? (reduceMotion ? 1 : Math.min(1, remaining / root.arrivalFade)) : 0;
                    if (remaining) {
                        hold.duration = reduceMotion ? remaining : Math.max(0, remaining - root.arrivalFade);
                        fade.duration = reduceMotion ? 0 : Math.min(remaining, root.arrivalFade);
                        pulse.start();
                    }
                }

                onArrivalEligibleChanged: Qt.callLater(tryArrival)
                onArrivalEndChanged: updateArrival()
                onReduceMotionChanged: updateArrival()
                Component.onCompleted: {
                    updateArrival();
                    Qt.callLater(tryArrival);
                }

                HoverHandler { id: cardHover }

                Rectangle {
                    id: accent
                    anchors.fill: parent
                    radius: card.radius
                    color: "transparent"
                    border.color: Theme.primary
                    border.width: 3
                    opacity: 0
                    z: 1
                }

                SequentialAnimation {
                    id: pulse

                    PauseAnimation { id: hold }

                    NumberAnimation {
                        id: fade
                        target: accent
                        property: "opacity"
                        to: 0
                    }
                }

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
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            sourceSize.width: 96
                            sourceSize.height: 96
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
                                text: Qt.formatDateTime(new Date(card.message.date), Qt.locale("en_US").dateTimeFormat(Locale.ShortFormat))
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.surfaceTextSecondary
                            }
                        }

                        DActionButton {
                            iconName: "delete"
                            Accessible.name: "Delete message"
                            enabled: root.daemon.connected && !root.daemon.deleting
                            onClicked: root.daemon.deleteMessages("/message/" + card.message.id)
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
                        Layout.fillWidth: true
                        text: card.message.message
                        textFormat: card.message.extras?.["client::display"]?.contentType === "text/markdown" ? Text.MarkdownText : Text.PlainText
                        wrapMode: Text.Wrap
                    }
                }
            }

            DScrollbar {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                targetFlickable: history
            }
        }
    }
}
