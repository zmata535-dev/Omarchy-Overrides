import QtQuick
import Quickshell
import Quickshell.Io
import "."

Item {
    id: root

    property bool loaded: false
    readonly property var panel: panelLoader.item

    function open() {
        if (panel) panel.open()
        else loaded = true
    }

    function close() {
        if (panel) panel.close()
        else loaded = false
    }

    function toggle() {
        if (panel) panel.toggle()
        else loaded = true
    }

    function toggleSide() {
        if (panel) panel.toggleSide()
    }

    Loader {
        id: panelLoader
        active: root.loaded
        sourceComponent: Component {
            OmarchyOverriders {
                onOpenedChanged: if (!opened && !openPending && !closing) root.loaded = false
            }
        }
        onLoaded: item.open()
    }

    IpcHandler {
        target: "omarchy-overriders"
        function open(): void { root.open() }
        function close(): void { root.close() }
        function toggle(): string {
            root.toggle()
            return root.panel && (root.panel.opened || root.panel.openPending) ? "open" : "closed"
        }
        function toggleSide(): void { root.toggleSide() }
    }
}
