import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root
    property string kind: "volume"
    property int value: 0
    property bool shown: false
    property bool layoutShown: false
    property string layoutName: ""
    property var palette: ({})

    function color(name, fallback) { return palette[name] || fallback; }
    function loadColors(text) {
        const colors = {};
        const pattern = /@define-color\s+([\w-]+)\s+(#[0-9a-fA-F]{6,8})\s*;/g;
        let match;
        while ((match = pattern.exec(text)) !== null) colors[match[1]] = match[2];
        if (Object.keys(colors).length) palette = colors;
    }
    readonly property string label: kind === "brightness" ? "Brightness" : kind === "mic" ? "Microphone" : "Volume"
    readonly property string icon: kind === "brightness" ? "☀" : kind === "mic" ? (value ? "󰍬" : "󰍭") : kind === "muted" || value === 0 ? "󰝟" : value < 35 ? "󰕿" : value < 70 ? "󰖀" : "󰕾"

    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/colors/colors.css"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onTextChanged: root.loadColors(text())
    }
    IpcHandler {
        target: "osd"
        function display(kind: string, value: int) {
            root.kind = kind;
            root.value = Math.max(0, Math.min(100, value));
            root.shown = true;
            hideTimer.restart();
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "activelayout") return;
            const parts = event.parse(2);
            if (parts.length < 2 || !parts[1]) return;
            root.layoutName = parts[1];
            root.layoutShown = true;
            layoutTimer.restart();
        }
    }
    Timer { id: hideTimer; interval: 1400; onTriggered: root.shown = false }
    Timer { id: layoutTimer; interval: 1400; onTriggered: root.layoutShown = false }
    PanelWindow {
        screen: Quickshell.screens.find(s => Hyprland.monitorFor(s)?.id === Hyprland.focusedMonitor?.id) ?? Quickshell.screens[0]
        anchors.bottom: true
        margins.bottom: 42
        implicitWidth: 310
        implicitHeight: 76
        exclusiveZone: 0
        color: "transparent"
        visible: root.layoutShown
        WlrLayershell.namespace: "keyboard-layout-osd"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        Rectangle {
            anchors.fill: parent
            radius: 20
            color: root.color("surface_container", "#1e2022")
            border.width: 1
            border.color: root.color("outline_variant", "#43474e")
            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 14
                Text { text: "󰌌"; color: root.color("primary", "#aac9f2"); font.family: "JetBrains Mono Nerd Font"; font.pixelSize: 24 }
                ColumnLayout {
                    Layout.fillWidth: true
                    Text { text: "Keyboard layout"; color: root.color("on_surface", "#e3e2e5"); font.pixelSize: 13; font.bold: true }
                    Text { Layout.fillWidth: true; text: root.layoutName; color: root.color("on_surface_variant", "#c3c6cf"); font.pixelSize: 13; elide: Text.ElideRight; textFormat: Text.PlainText }
                }
            }
        }
    }
    PanelWindow {
        id: window
        screen: Quickshell.screens.find(s => Hyprland.monitorFor(s)?.id === Hyprland.focusedMonitor?.id) ?? Quickshell.screens[0]
        anchors.bottom: true
        margins.bottom: 42
        implicitWidth: 310
        implicitHeight: 76
        exclusiveZone: 0
        color: "transparent"
        visible: root.shown
        WlrLayershell.namespace: "system-osd"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        Rectangle {
            anchors.fill: parent
            radius: 20
            color: root.color("surface_container", "#1e2022")
            border.width: 1
            border.color: root.color("outline_variant", "#43474e")
            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 14
                Text {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    text: root.icon
                    color: root.color("primary", "#aac9f2")
                    font.family: "JetBrains Mono Nerd Font"
                    font.pixelSize: 24
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: root.label; color: root.color("on_surface", "#e3e2e5"); font.pixelSize: 13; font.bold: true; Layout.fillWidth: true }
                        Text { text: root.kind === "mic" ? (root.value ? "On" : "Off") : root.kind === "muted" ? "Muted" : root.value + "%"; color: root.color("on_surface_variant", "#c3c6cf"); font.pixelSize: 13 }
                    }
                    Rectangle {
                        visible: root.kind !== "mic"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 8
                        radius: 4
                        color: root.color("surface_container_highest", "#333537")
                        Rectangle {
                            width: parent.width * (root.kind === "muted" ? 0 : root.value / 100)
                            height: parent.height
                            radius: parent.radius
                            color: root.color("primary", "#aac9f2")
                            Behavior on width { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
        }
    }
}
