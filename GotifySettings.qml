import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root

    pluginId: "gotify"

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
        text: root.loadValue("GOTIFY_URL", "")
    }

    StyledText { text: "Client token" }

    DTextField {
        id: token
        width: parent.width
        placeholderText: "Gotify client token"
        echoMode: TextInput.Password
        showPasswordToggle: true
        text: root.loadValue("GOTIFY_CLIENT_TOKEN", "")
    }

    DButton {
        text: "Apply"
        onClicked: {
            const serverUrl = server.text.trim();
            const clientToken = token.text.trim();
            root.saveValue("GOTIFY_URL", serverUrl);
            root.saveValue("GOTIFY_CLIENT_TOKEN", clientToken);
        }
    }
}
