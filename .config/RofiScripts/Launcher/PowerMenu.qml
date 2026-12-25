import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    required property var controller
    function focusMenu() { powerFocus.forceActiveFocus() }
    id: powerWindow
    screen: Quickshell.screens.find(s => Hyprland.monitorFor(s)?.id === Hyprland.focusedMonitor?.id) ?? Quickshell.screens[0]
    implicitWidth: Math.min(1500, screen ? screen.width - 40 : 1500)
    implicitHeight: Math.min(240, screen ? screen.height - 40 : 240)
    visible: controller.menuOpen && controller.page === "power"
    color: "transparent"
    WlrLayershell.namespace: "power-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    Rectangle {
        anchors.fill: parent; radius: 20
        color: controller.color("surface", "#121316")
        Item {
            id: powerFocus
            anchors.fill: parent; focus: true
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) controller.menuOpen = false;
                else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                    const now = Date.now();
                    if (!event.isAutoRepeat || now - controller.lastNavigationTime >= 60) {
                        const delta = event.key === Qt.Key_Left || event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier)) ? -1 : 1;
                        controller.powerIndex = (controller.powerIndex + delta + controller.powerItems.length) % controller.powerItems.length;
                        controller.lastNavigationTime = now;
                    }
                }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) controller.choosePower(controller.powerIndex);
                else return;
                event.accepted = true;
            }
            Rectangle {
                x: 24 + controller.powerIndex * (width + powerRow.spacing); y: 24
                width: (powerFocus.width - 48 - 20) / 6; height: powerFocus.height - 48; radius: 18
                color: controller.color("surface-container-highest", "#333537")
                Behavior on x { enabled: powerWindow.visible; NumberAnimation { duration: 140 } }
            }
            Row {
                id: powerRow
                anchors.fill: parent; anchors.margins: 24; spacing: 4
                Repeater {
                    model: controller.powerItems
                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: (powerFocus.width - 48 - 20) / 6; height: powerFocus.height - 48
                        Text { anchors.centerIn: parent; text: modelData.icon; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: Math.min(120, parent.width * 0.62); color: controller.color("secondary", "#aac9f2") }
                        MouseArea {
                            anchors.fill: parent; hoverEnabled: true
                            property point lastPointer: Qt.point(0, 0)
                            onEntered: lastPointer = mapToGlobal(mouseX, mouseY)
                            onPositionChanged: function(event) {
                                const pointer = mapToGlobal(event.x, event.y);
                                if (pointer.x !== lastPointer.x || pointer.y !== lastPointer.y) controller.powerIndex = index;
                                lastPointer = pointer;
                            }
                            onClicked: controller.choosePower(index)
                        }
                    }
                }
            }
        }
    }
}
