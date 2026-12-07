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
    signal closeRequested
    signal keyboardActivity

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

            DScrollbar {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                targetFlickable: history
            }
        }
    }
}
