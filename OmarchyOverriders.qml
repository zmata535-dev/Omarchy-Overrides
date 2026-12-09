import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui

Item {
    id: root

    property bool opened: false
    property bool cardFocused: false
    property bool hiddenByHotCorner: false
    property var targetScreen: null
    property bool panelMapped: true
    property real cardX: 0
    property real openTargetX: 0
    property real exitX: 0
    property bool closing: false
    property bool cardOnRight: true
    readonly property int cornerRadius: 8
    property real osdBackgroundOpacity: 69
    property real notificationBackgroundOpacity: 100
    property int windowGap: 5
    property bool windowGapEnabled: true
    property bool osdOverrideEnabled: false
    property bool notificationOverrideEnabled: false
    readonly property string settingsPath: Quickshell.env("HOME") + "/.config/omarchy/overriders.json"
    readonly property string shellConfigPath: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    width: targetScreen ? targetScreen.width : 0
    height: targetScreen ? targetScreen.height : 0

    function restoreSettings(raw) {
        try {
            var saved = JSON.parse(String(raw || "{}"))
            if (saved && typeof saved.osdBackgroundOpacity === "number" && isFinite(saved.osdBackgroundOpacity))
                osdBackgroundOpacity = Math.max(0, Math.min(100, saved.osdBackgroundOpacity))
            if (saved && typeof saved.notificationBackgroundOpacity === "number" && isFinite(saved.notificationBackgroundOpacity))
                notificationBackgroundOpacity = Math.max(0, Math.min(100, saved.notificationBackgroundOpacity))
            if (saved && typeof saved.windowGap === "number" && isFinite(saved.windowGap))
                windowGap = Math.max(0, Math.min(30, Math.round(saved.windowGap)))
            if (saved && typeof saved.windowGapEnabled === "boolean")
                windowGapEnabled = saved.windowGapEnabled
            else if (saved && typeof saved.overridesEnabled === "boolean")
                windowGapEnabled = saved.overridesEnabled
            if (!windowGapEnabled) clearWindowGapOverride()
        } catch (error) {
            console.warn("Omarchy Overriders could not read settings:", error)
        }
    }

    function saveSettings() {
        settingsFile.setText(JSON.stringify({
            osdBackgroundOpacity: osdBackgroundOpacity,
            notificationBackgroundOpacity: notificationBackgroundOpacity,
            windowGap: windowGap,
            windowGapEnabled: windowGapEnabled
        }, null, 2) + "\n")
    }

    function setOsdBackgroundOpacity(value) {
        osdBackgroundOpacity = Math.max(0, Math.min(100, Math.round(Number(value) || 0)))
        saveSettings()
    }

    function setNotificationBackgroundOpacity(value) {
        notificationBackgroundOpacity = Math.max(0, Math.min(100, Math.round(Number(value) || 0)))
        saveSettings()
    }

    function setWindowGap(value) {
        windowGap = Math.max(0, Math.min(30, Math.round(Number(value) || 0)))
        saveSettings()
        if (windowGapEnabled) applyWindowGap()
    }

    function applyWindowGap() {
        gapConfigFile.setText("hl.config({ general = { gaps_in = " + windowGap
            + ", gaps_out = " + windowGap + " } })\n")
    }

    function clearWindowGapOverride() {
        gapConfigFile.setText("")
    }

    function toggleWindowGap() {
        windowGapEnabled = !windowGapEnabled
        saveSettings()
        if (windowGapEnabled) applyWindowGap()
        else clearWindowGapOverride()
    }

    function refreshPluginStates(raw) {
        try {
            var config = JSON.parse(String(raw || "{}"))
            var entries = Array.isArray(config.plugins) ? config.plugins : []
            function hasPlugin(id) {
                for (var i = 0; i < entries.length; i++) {
                    var entry = entries[i]
                    if (String(typeof entry === "string" ? entry : (entry && entry.id) || "") === id)
                        return true
                }
                return false
            }
            osdOverrideEnabled = hasPlugin("zm.osd")
            notificationOverrideEnabled = hasPlugin("zm.notifications")
        } catch (error) {
            console.warn("Omarchy Overriders could not read shell plugin state:", error)
        }
    }

    function setPluginOverride(id, enabled, process) {
        if (process.running) return
        process.command = ["omarchy", "plugin", enabled ? "enable" : "disable", id]
        process.running = true
    }

    function toggleOsdOverride() {
        setPluginOverride("zm.osd", !osdOverrideEnabled, osdPluginProcess)
    }

    function toggleNotificationOverride() {
        setPluginOverride("zm.notifications", !notificationOverrideEnabled, notificationPluginProcess)
    }

    FileView {
        id: settingsFile
        path: root.settingsPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.restoreSettings(text())
    }

    FileView {
        id: shellConfigFile
        path: root.shellConfigPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.refreshPluginStates(text())
    }

    FileView {
        id: gapConfigFile
        path: Quickshell.env("HOME") + "/.config/hypr/overriders-gaps.lua"
        atomicWrites: true
        printErrors: false
        onSaved: reloadHyprlandTimer.restart()
    }

    Timer {
        id: reloadHyprlandTimer
        interval: 250
        repeat: false
        onTriggered: reloadHyprland.running = true
    }

    Process {
        id: reloadHyprland
        command: ["hyprctl", "reload"]
        running: false
    }

    Process {
        id: osdPluginProcess
        command: []
        running: false
        onExited: shellConfigFile.reload()
    }

    Process {
        id: notificationPluginProcess
        command: []
        running: false
        onExited: shellConfigFile.reload()
    }

    function focusedScreen() {
        var monitor = Hyprland.focusedMonitor
        var name = monitor ? String(monitor.name || "") : ""
        for (var i = 0; i < Quickshell.screens.length; i++)
            if (Quickshell.screens[i].name === name) return Quickshell.screens[i]
        return Quickshell.screens.length ? Quickshell.screens[0] : null
    }

    function screenAtPointer(rawPosition) {
        var match = String(rawPosition || "").match(/(-?\d+)\s*,\s*(-?\d+)/)
        if (!match) return null
        var x = Number(match[1])
        var y = Number(match[2])
        for (var i = 0; i < Quickshell.screens.length; i++) {
            var screen = Quickshell.screens[i]
            if (x >= screen.x && x < screen.x + screen.width
                && y >= screen.y && y < screen.y + screen.height) return screen
        }
        return null
    }

    function open() {
        cardFocused = false
        hiddenByHotCorner = false
        if (closing) {
            slideOut.stop()
            closing = false
        }
        openPending = true
        pointerPositionProcess.running = true
    }

    function toggle() {
        if (closing) open()
        else if (opened || openPending) close()
        else open()
    }

    function focusPanel() {
        cardFocused = true
    }

    function raisePanel() {
        focusPanel()
    }

    function targetSideX() {
        return cardOnRight ? Math.max(0, root.width - panelCard.width - 2) : 2
    }

    function toggleSide() {
        cardOnRight = !cardOnRight
        animateIntoSavedSide()
    }

    function close() {
        openPending = false
        cardFocused = false
        hiddenByHotCorner = false
        if (!opened || closing) return
        closing = true
        exitX = cardOnRight ? root.width + 12 : -panelCard.width - 12
        slideOut.to = exitX
        slideOut.start()
    }

    function animateIntoSavedSide() {
        Qt.callLater(function() {
            if (!root.opened || !root.targetScreen || root.closing || root.width <= 0 || panelCard.width <= 0) return
            root.openTargetX = root.targetSideX()
            root.cardX = root.cardOnRight ? root.width + 12 : -panelCard.width - 12
            slideIn.to = root.openTargetX
            slideIn.restart()
        })
    }

    property bool openPending: false

    Process {
        id: pointerPositionProcess
        command: ["hyprctl", "cursorpos"]
        running: false
        stdout: StdioCollector { id: pointerPositionOutput }
        onExited: function(exitCode) {
            if (!root.openPending) return
            root.openPending = false
            root.targetScreen = exitCode === 0
                ? root.screenAtPointer(pointerPositionOutput.text) : null
            if (!root.targetScreen) root.targetScreen = root.focusedScreen()
            root.opened = !!root.targetScreen
            if (root.opened) {
                root.focusPanel()
                root.animateIntoSavedSide()
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: root.opened
        onActivated: root.close()
    }

    NumberAnimation {
        id: slideIn
        target: root
        property: "cardX"
        to: root.openTargetX
        duration: 300
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: slideOut
        target: root
        property: "cardX"
        from: root.cardX
        to: root.exitX
        duration: 240
        easing.type: Easing.InCubic
        onFinished: {
            root.closing = false
            root.opened = false
            root.targetScreen = null
        }
    }

    onWidthChanged: {
        if (opened && targetScreen && !closing && !slideIn.running) {
            openTargetX = targetSideX()
            cardX = openTargetX
        }
    }

    PanelWindow {
        id: panel
        screen: root.targetScreen
        visible: root.opened && !!root.targetScreen && !root.hiddenByHotCorner && root.panelMapped
        onVisibleChanged: if (!visible) root.cardFocused = false
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "omarchy-overriders"
        WlrLayershell.keyboardFocus: root.cardFocused ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        mask: Region { Region { item: panelCard } }

        Ui.BorderSurface {
            id: panelCard
            width: Math.min(340, root.width)
            height: Math.min(360, Math.max(0, root.height - 32))
            x: root.cardX
            y: Math.max(16, Math.round((root.height - height) / 2))
            radius: Style.cornerRadius
            opacity: 0.92
            color: Commons.Color.menu.background
            borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Style.normalBorderWidth)

            TapHandler {
                acceptedButtons: Qt.LeftButton
                grabPermissions: PointerHandler.CanTakeOverFromAnything
                onPressedChanged: if (pressed) root.raisePanel()
            }

            HoverHandler {
                id: panelHover
                onHoveredChanged: if (!hovered) root.cardFocused = false
            }

            Keys.onEscapePressed: root.close()
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                    root.close()
                    event.accepted = true
                }
            }

            MouseArea {
                anchors.fill: parent
                onPressed: root.raisePanel()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Style.space(14)
                spacing: Style.space(10)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Style.space(8)
                    Layout.preferredHeight: Style.space(30)

                    Text {
                        text: "Omarchy Overriders"
                        color: Commons.Color.menu.text
                        font.family: Style.font.family
                        font.pixelSize: Style.font.subtitle
                        font.bold: true
                    }

                    Item { Layout.fillWidth: true }

                    ShellButton {
                        id: sideButton
                        Layout.preferredWidth: 28
                        implicitWidth: 28
                        implicitHeight: 28
                        font.pixelSize: 12
                        text: "↹"
                        contentItem: Text {
                            text: "↹"
                            color: sideButton.hovered ? "#abc7ff" : "#dce5f2"
                            font: sideButton.font
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        ShellToolTip {
                            parent: parent
                            visible: parent.hovered
                            text: root.cardOnRight ? "Move to left side" : "Move to right side"
                        }
                        background: Rectangle {
                            radius: root.cornerRadius
                            color: parent.hovered ? "#273650" : "#161d2a"
                            border.width: 1
                            border.color: parent.hovered ? "#abc7ff" : "#2b364a"
                        }
                        onClicked: root.toggleSide()
                    }

                    ShellButton {
                        Layout.preferredWidth: 28
                        implicitWidth: 28
                        implicitHeight: 28
                        font.pixelSize: 12
                        text: "󰑐"
                        contentItem: Text {
                            text: "󰑐"
                            color: parent.hovered ? "#abc7ff" : "#dce5f2"
                            font: parent.font
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        ShellToolTip {
                            parent: parent
                            visible: parent.hovered
                            text: "Restart shell"
                        }
                        background: Rectangle {
                            radius: root.cornerRadius
                            color: parent.hovered ? "#273650" : "#161d2a"
                            border.width: 1
                            border.color: parent.hovered ? "#abc7ff" : "#2b364a"
                        }
                        onClicked: Quickshell.execDetached(["omarchy", "restart", "shell"])
                    }

                    ShellButton {
                        Layout.preferredWidth: 28
                        implicitWidth: 28
                        implicitHeight: 28
                        font.pixelSize: 12
                        text: "×"
                        background: Rectangle {
                            radius: root.cornerRadius
                            color: parent.hovered ? "#273650" : "#161d2a"
                            border.width: 1
                            border.color: parent.hovered ? "#abc7ff" : "#2b364a"
                        }
                        onClicked: root.close()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: Style.space(8)

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Style.cornerRadius
                        color: Qt.darker(Commons.Color.menu.background, 1.12)
                        border.width: 1
                        border.color: Commons.Color.menu.border

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: Style.space(12)
                            spacing: Style.space(5)

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "On-screen display"
                                    color: Commons.Color.menu.text
                                    font.family: Style.font.family
                                    font.pixelSize: Style.font.body
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: Math.round(root.osdBackgroundOpacity) + "%"
                                    color: "#abc7ff"
                                    font.family: Style.font.family
                                    font.pixelSize: Style.font.body
                                    font.bold: true
                                }
                                ShellButton {
                                    Layout.preferredWidth: 42
                                    implicitWidth: 42
                                    implicitHeight: 24
                                    font.pixelSize: 10
                                    text: root.osdOverrideEnabled ? "ON" : "OFF"
                                    ShellToolTip {
                                        parent: parent
                                        visible: parent.hovered
                                        text: root.osdOverrideEnabled ? "Disable override and restore Omarchy OSD" : "Enable OSD override"
                                    }
                                    background: Rectangle {
                                        radius: root.cornerRadius
                                        color: parent.hovered ? "#273650" : (root.osdOverrideEnabled ? "#14201a" : "#161d2a")
                                        border.width: 1
                                        border.color: root.osdOverrideEnabled ? "#365e47" : (parent.hovered ? "#abc7ff" : "#2b364a")
                                    }
                                    onClicked: root.toggleOsdOverride()
                                }
                            }

                            Text {
                                text: "Background opacity"
                                color: "#8092ab"
                                font.family: Style.font.family
                                font.pixelSize: Style.font.caption
                            }

                            Slider {
                                id: osdOpacitySlider
                                Layout.fillWidth: true
                                from: 0
                                to: 100
                                stepSize: 1
                                value: root.osdBackgroundOpacity
                                enabled: root.osdOverrideEnabled
                                background: Rectangle {
                                    x: osdOpacitySlider.leftPadding
                                    y: osdOpacitySlider.topPadding + osdOpacitySlider.availableHeight / 2 - height / 2
                                    width: osdOpacitySlider.availableWidth
                                    height: Style.space(5)
                                    radius: height / 2
                                    color: "#202a39"
                                    Rectangle {
                                        width: osdOpacitySlider.visualPosition * parent.width
                                        height: parent.height
                                        radius: parent.radius
                                        color: "#abc7ff"
                                    }
                                }
                                onMoved: root.setOsdBackgroundOpacity(value)
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Style.cornerRadius
                        color: Qt.darker(Commons.Color.menu.background, 1.12)
                        border.width: 1
                        border.color: Commons.Color.menu.border

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: Style.space(12)
                            spacing: Style.space(5)

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "Notifications"
                                    color: Commons.Color.menu.text
                                    font.family: Style.font.family
                                    font.pixelSize: Style.font.body
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: Math.round(root.notificationBackgroundOpacity) + "%"
                                    color: "#abc7ff"
                                    font.family: Style.font.family
                                    font.pixelSize: Style.font.body
                                    font.bold: true
                                }
                                ShellButton {
                                    Layout.preferredWidth: 42
                                    implicitWidth: 42
                                    implicitHeight: 24
                                    font.pixelSize: 10
                                    text: root.notificationOverrideEnabled ? "ON" : "OFF"
                                    ShellToolTip {
                                        parent: parent
                                        visible: parent.hovered
                                        text: root.notificationOverrideEnabled ? "Disable override and restore Omarchy notifications" : "Enable notification override"
                                    }
                                    background: Rectangle {
                                        radius: root.cornerRadius
                                        color: parent.hovered ? "#273650" : (root.notificationOverrideEnabled ? "#14201a" : "#161d2a")
                                        border.width: 1
                                        border.color: root.notificationOverrideEnabled ? "#365e47" : (parent.hovered ? "#abc7ff" : "#2b364a")
                                    }
                                    onClicked: root.toggleNotificationOverride()
                                }
                            }

                            Text {
                                text: "Background opacity"
                                color: "#8092ab"
                                font.family: Style.font.family
                                font.pixelSize: Style.font.caption
                            }

                            Slider {
                                id: notificationOpacitySlider
                                Layout.fillWidth: true
                                from: 0
                                to: 100
                                stepSize: 1
                                value: root.notificationBackgroundOpacity
                                enabled: root.notificationOverrideEnabled
                                background: Rectangle {
                                    x: notificationOpacitySlider.leftPadding
                                    y: notificationOpacitySlider.topPadding + notificationOpacitySlider.availableHeight / 2 - height / 2
                                    width: notificationOpacitySlider.availableWidth
                                    height: Style.space(5)
                                    radius: height / 2
                                    color: "#202a39"
                                    Rectangle {
                                        width: notificationOpacitySlider.visualPosition * parent.width
                                        height: parent.height
                                        radius: parent.radius
                                        color: "#abc7ff"
                                    }
                                }
                                onMoved: root.setNotificationBackgroundOpacity(value)
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Style.cornerRadius
                        color: Qt.darker(Commons.Color.menu.background, 1.12)
                        border.width: 1
                        border.color: Commons.Color.menu.border

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: Style.space(12)
                            spacing: Style.space(5)

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "Hyprland window gaps"
                                    color: Commons.Color.menu.text
                                    font.family: Style.font.family
                                    font.pixelSize: Style.font.body
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: root.windowGap + " px"
                                    color: "#abc7ff"
                                    font.family: Style.font.family
                                    font.pixelSize: Style.font.body
                                    font.bold: true
                                }
                                ShellButton {
                                    Layout.preferredWidth: 42
                                    implicitWidth: 42
                                    implicitHeight: 24
                                    font.pixelSize: 10
                                    text: root.windowGapEnabled ? "ON" : "OFF"
                                    ShellToolTip {
                                        parent: parent
                                        visible: parent.hovered
                                        text: root.windowGapEnabled ? "Disable gap override and restore theme gaps" : "Enable window gap override"
                                    }
                                    background: Rectangle {
                                        radius: root.cornerRadius
                                        color: parent.hovered ? "#273650" : (root.windowGapEnabled ? "#14201a" : "#161d2a")
                                        border.width: 1
                                        border.color: root.windowGapEnabled ? "#365e47" : (parent.hovered ? "#abc7ff" : "#2b364a")
                                    }
                                    onClicked: root.toggleWindowGap()
                                }
                            }

                            Text {
                                text: "Inner and outer gaps"
                                color: "#8092ab"
                                font.family: Style.font.family
                                font.pixelSize: Style.font.caption
                            }

                            Slider {
                                id: windowGapSlider
                                Layout.fillWidth: true
                                from: 0
                                to: 30
                                stepSize: 1
                                value: root.windowGap
                                enabled: root.windowGapEnabled
                                background: Rectangle {
                                    x: windowGapSlider.leftPadding
                                    y: windowGapSlider.topPadding + windowGapSlider.availableHeight / 2 - height / 2
                                    width: windowGapSlider.availableWidth
                                    height: Style.space(5)
                                    radius: height / 2
                                    color: "#202a39"
                                    Rectangle {
                                        width: windowGapSlider.visualPosition * parent.width
                                        height: parent.height
                                        radius: parent.radius
                                        color: "#abc7ff"
                                    }
                                }
                                onMoved: root.setWindowGap(value)
                            }
                        }
                    }
                }
            }
        }
    }
}
