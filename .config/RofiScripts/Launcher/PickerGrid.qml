import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

GridView {
    required property var controller
    id: appsGrid
    visible: controller.gridPage
    anchors.fill: parent; clip: true
    cellWidth: width / controller.gridColumns; cellHeight: height / (controller.page === "wallpaperPicker" ? 2 : 4)
    readonly property int pageNumber: Math.max(0, Math.floor(controller.selectedIndex / controller.gridPageSize))
    model: controller.gridPage ? controller.filteredItems.slice(pageNumber * controller.gridPageSize, pageNumber * controller.gridPageSize + controller.gridPageSize) : []
    currentIndex: controller.selectedIndex < 0 ? -1 : controller.selectedIndex % controller.gridPageSize
    boundsBehavior: Flickable.StopAtBounds
    interactive: false
    highlightFollowsCurrentItem: true
    highlightMoveDuration: controller.changingPage ? 0 : 140
    highlight: Rectangle {
        width: appsGrid.cellWidth - 10; height: appsGrid.cellHeight - 10; radius: 18
        color: controller.color("surface-container-highest", "#333537")
    }
    delegate: Item {
        required property var modelData
        required property int index
        width: appsGrid.cellWidth; height: appsGrid.cellHeight
        Column {
            anchors.centerIn: parent; width: parent.width - 16; spacing: 10
            Image {
                id: gridIcon
                anchors.horizontalCenter: parent.horizontalCenter
                width: modelData.wallpaper ? parent.width - 16 : 54; height: modelData.wallpaper ? Math.max(100, appsGrid.cellHeight - 80) : 54; fillMode: Image.PreserveAspectFit
                asynchronous: true; sourceSize.width: modelData.wallpaper ? 500 : 64; sourceSize.height: modelData.wallpaper ? 300 : 64
                source: modelData.wallpaper ? modelData.image : (modelData.entry && modelData.entry.icon ? Quickshell.iconPath(modelData.entry.icon, true) : "")
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; visible: !modelData.wallpaper && gridIcon.status !== Image.Ready; text: ""; color: controller.color("secondary", "#aac9f2"); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 36 }
            Text { width: parent.width; text: modelData.label; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; color: controller.color("secondary", "#aac9f2"); font.family: "JetBrainsMono Nerd Font Propo"; font.pixelSize: 28 }
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            property point lastPointer: Qt.point(0, 0)
            onEntered: lastPointer = mapToGlobal(mouseX, mouseY)
            onPositionChanged: function(event) {
                const pointer = mapToGlobal(event.x, event.y);
                if (!controller.suppressHoverSelection && (pointer.x !== lastPointer.x || pointer.y !== lastPointer.y))
                    controller.selectedIndex = appsGrid.pageNumber * controller.gridPageSize + index;
                lastPointer = pointer;
            }
            onWheel: function(wheel) {
                const delta = wheel.angleDelta.y || wheel.angleDelta.x;
                if (delta !== 0) controller.move(delta < 0 ? 1 : -1);
                wheel.accepted = true;
            }
            onClicked: controller.choose(appsGrid.pageNumber * controller.gridPageSize + index)
        }
    }
}
