pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: root

    readonly property var daemon: pluginService?.pluginDaemonInstances[pluginId] ?? null
    horizontalBarPill: logo
    verticalBarPill: logo
    pillRightClickAction: () => daemon?.toggleCenter(parentScreen)
    layerNamespacePlugin: "gotify"

    Component {
        id: logo

        DSVGIcon {
            source: Qt.resolvedUrl("assets/gotify.svg").toString()
            size: root.iconSize
            colorOverride: !root.daemon?.connected ? Theme.error : root.daemon.hasNewMessages ? Theme.success : Theme.surfaceText
            Accessible.role: Accessible.Button
            Accessible.name: "Gotify notifications"
            Accessible.description: root.daemon?.connectionStatus ?? "Disconnected"
        }
    }
}
