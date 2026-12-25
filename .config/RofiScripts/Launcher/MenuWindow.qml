import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: menuWindow
    required property var controller
    property alias searchField: search
    required property bool loadingWallpapers
    screen: Quickshell.screens.find(s => Hyprland.monitorFor(s)?.id === Hyprland.focusedMonitor?.id) ?? Quickshell.screens[0]
    implicitWidth: Math.min(controller.page === "wallpaperPicker" ? 1500 : (controller.page === "applications" ? 1000 : 592), screen ? screen.width - 40 : 1500)
    implicitHeight: Math.min(controller.gridPage ? 820 : (controller.page === "main" ? 605 : 682), screen ? screen.height - 40 : 820)
    color: "transparent"
    visible: controller.menuOpen && controller.page !== "power"
    WlrLayershell.namespace: "main-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    Rectangle {
        anchors.fill: parent
        radius: 20
        color: controller.color("surface", "#121316")
        ColumnLayout {
            anchors.fill: parent; anchors.leftMargin: 26; anchors.rightMargin: 26; anchors.topMargin: 32; anchors.bottomMargin: 32; spacing: 26
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 65; radius: 12
                color: controller.color("surface-container", "#1e2022")
                Text { id: searchIcon; x: 18; anchors.verticalCenter: parent.verticalCenter; text: ""; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 28; color: controller.color("secondary", "#aac9f2") }
                Text {
                    id: pageIndicator
                    anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                    visible: controller.gridPage && controller.filteredItems.length > 0
                    text: (Math.floor(controller.selectedIndex / controller.gridPageSize) + 1) + " / " + Math.ceil(controller.filteredItems.length / controller.gridPageSize)
                    color: controller.color("secondary", "#aac9f2"); font.pixelSize: 16
                }
                TextInput {
                    id: search
                    anchors.left: searchIcon.right; anchors.right: pageIndicator.visible ? pageIndicator.left : parent.right; anchors.leftMargin: 12; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                    focus: true; clip: true; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 28
                    cursorDelegate: Item { width: 0 }
                    color: controller.color("secondary", "#aac9f2")
                    selectionColor: controller.color("primary", "#aac9f2")
                    selectedTextColor: controller.color("on-primary", "#0d3253")
                    onTextChanged: controller.filter()
                    Text { anchors.verticalCenter: parent.verticalCenter; visible: !search.text; text: "Search..."; font.family: search.font.family; font.pixelSize: search.font.pixelSize; color: controller.color("secondary", "#aac9f2") }
                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Escape) { controller.menuOpen = false; event.accepted = true; }
                        else if (controller.gridPage && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) { controller.moveApplicationPage(event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1); event.accepted = true; }
                        else if (event.key === Qt.Key_Left && controller.page === "applications") { controller.move(-1); event.accepted = true; }
                        else if (event.key === Qt.Key_Left && controller.page === "wallpaperPicker") { if (event.modifiers & Qt.AltModifier) controller.setPage("wallpapers", true); else controller.move(-1); event.accepted = true; }
                        else if (event.key === Qt.Key_Left) { if (controller.page === "main") controller.menuOpen = false; else controller.setPage(controller.parents[controller.page], true); event.accepted = true; }
                        else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                            const now = Date.now();
                            if (!event.isAutoRepeat || now - controller.lastNavigationTime >= 60) {
                                controller.move((event.key === Qt.Key_Up ? -1 : 1) * (controller.gridPage ? controller.gridColumns : 1));
                                controller.lastNavigationTime = now;
                            }
                            event.accepted = true;
                        }
                        else if (event.key === Qt.Key_Right && controller.gridPage) { controller.move(1); event.accepted = true; }
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Right) { controller.choose(controller.selectedIndex); event.accepted = true; }
                    }
                }
            }
            Item {
                Layout.fillWidth: true; Layout.fillHeight: true
                Text { anchors.centerIn: parent; visible: !controller.filteredItems.length; text: controller.page === "wallpaperPicker" && controller.wallpaperError ? controller.wallpaperError : (controller.page === "wallpaperPicker" && menuWindow.loadingWallpapers ? "Loading..." : "No results!"); color: controller.color("error", "#ffb4ab"); font.pixelSize: 16 }
                ListView {
                    visible: !controller.gridPage
                    anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 5; clip: true; spacing: 12
                    model: controller.gridPage ? [] : controller.filteredItems
                    boundsBehavior: Flickable.StopAtBounds
                    currentIndex: controller.selectedIndex
                    highlightFollowsCurrentItem: true
                    highlightMoveDuration: controller.changingPage ? 0 : 140
                    highlightResizeDuration: 0
                    highlight: Rectangle {
                        radius: 18
                        color: controller.color("surface-container-highest", "#333537")
                    }
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: ListView.view.width; height: 65; radius: 18
                        color: "transparent"
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18; spacing: 12
                            Item {
                                Layout.preferredWidth: 28; Layout.preferredHeight: 36
                                Image {
                                    id: appIcon
                                    anchors.centerIn: parent; width: 28; height: 28
                                    source: modelData.entry && modelData.entry.icon ? Quickshell.iconPath(modelData.entry.icon, true) : ""
                                    fillMode: Image.PreserveAspectFit
                                }
                                Text { anchors.centerIn: parent; visible: appIcon.status !== Image.Ready; text: modelData.entry ? "" : (modelData.icon || ""); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 28; color: controller.color("secondary", "#aac9f2") }
                            }
                            Text { Layout.fillWidth: true; text: controller.displayLabel(modelData); elide: Text.ElideRight; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 28; color: controller.color("secondary", "#aac9f2") }
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            property point lastPointer: Qt.point(0, 0)
                            onEntered: lastPointer = mapToGlobal(mouseX, mouseY)
                            onPositionChanged: function(event) {
                                const pointer = mapToGlobal(event.x, event.y);
                                if (!controller.suppressHoverSelection && (pointer.x !== lastPointer.x || pointer.y !== lastPointer.y))
                                    controller.selectedIndex = index;
                                lastPointer = pointer;
                            }
                            onClicked: controller.choose(index)
                        }
                    }
                }
                PickerGrid { controller: menuWindow.controller }
            }
        }
    }
}
