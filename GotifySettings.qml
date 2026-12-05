import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root

    pluginId: "gotify"

    readonly property var daemon: pluginService?.pluginDaemonInstances[pluginId] ?? null
    property bool confirming: false
    readonly property string savedUrl: loadValue("GOTIFY_URL", "")
    readonly property string savedToken: loadValue("GOTIFY_CLIENT_TOKEN", "")

    Row {
        spacing: Theme.spacingS

        DSVGIcon {
            anchors.verticalCenter: parent.verticalCenter
            source: Qt.resolvedUrl("assets/gotify.svg").toString()
            size: Theme.iconSize
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: "Gotify"
            font.bold: true
            Accessible.role: Accessible.Heading
        }
    }

    StyledText { text: "Gotify server URL" }

    DTextField {
        id: server
        width: parent.width
        placeholderText: "https://gotify.example.com"
        text: root.savedUrl
        readOnly: !root.daemon || root.daemon.testing || root.daemon.configured
    }

    StyledText { text: "Client token" }

    DTextField {
        id: token
        width: parent.width
        placeholderText: "Gotify client token"
        echoMode: TextInput.Password
        showPasswordToggle: true
        text: root.savedToken
        readOnly: !root.daemon || root.daemon.testing || root.daemon.configured
    }

    StyledText {
        width: parent.width
        text: root.daemon?.connectionStatus ?? "Waiting for the Gotify plugin…"
        color: root.daemon?.connected ? Theme.success
            : !root.daemon || root.daemon.testing || text === "Not configured" || text === "Connecting…" ? Theme.surfaceTextSecondary : Theme.error
        wrapMode: Text.Wrap
        Accessible.role: Accessible.StatusBar
    }

    DButton {
        text: root.daemon?.configured ? "Revoke" : "Apply"
        iconName: danger ? "delete" : ""
        danger: root.daemon?.configured ?? false
        busy: root.daemon?.testing ?? false
        enabled: !!root.daemon && !busy && !root.confirming
        visible: !root.confirming
        onClicked: {
            if (root.daemon.configured) {
                root.confirming = true;
                confirmation.reset();
            } else {
                root.daemon.testConfiguration(server.text, token.text);
            }
        }
    }

    DConfirmDialogContent {
        id: confirmation
        width: parent.width
        visible: root.confirming
        confirmTitle: "Revoke local access?"
        confirmMessage: "This disconnects Gotify and removes the client token from this Dux Shell profile. The token remains valid on the server."
        confirmButtonText: "Revoke"
        danger: true
        onButtonActivated: button => {
            root.confirming = false;
            if (button === 1)
                root.daemon?.revokeConfiguration();
        }
        onCancelled: root.confirming = false
    }

    DDropdown {
        width: parent.width
        text: "Notification center position"
        options: ["Right", "Left"]
        optionValues: ["right", "left"]
        currentValue: root.loadValue("NOTIFICATION_CENTER_POSITION", "right") === "left" ? "left" : "right"
        onValueChanged: value => root.saveValue("NOTIFICATION_CENTER_POSITION", value)
    }

    DDropdown {
        width: parent.width
        text: "Notification center background"
        options: ["Dux default", "Transparent"]
        optionValues: ["default", "transparent"]
        currentValue: root.loadValue("NOTIFICATION_CENTER_BACKGROUND", "default") === "transparent" ? "transparent" : "default"
        onValueChanged: value => root.saveValue("NOTIFICATION_CENTER_BACKGROUND", value)
    }
}
