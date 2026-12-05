import QtQuick
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root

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
            root.saveValue("GOTIFY_URL", server.text.trim());
            root.saveValue("GOTIFY_CLIENT_TOKEN", token.text.trim());
        }
    }
}
