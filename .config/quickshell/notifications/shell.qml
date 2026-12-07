import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Services.Notifications

ShellRoot {
    id: root
    // Base size for notification text and icons; all other font sizes are relative to it.
    readonly property real textSize: 16
    readonly property real contentScale: textSize / 14
    // Used until Hyprland reports its current general.gaps_out values.
    property var outerGaps: [15, 15, 15, 15]
    property var palette: ({})
    property var history: []
    property var collapsedGroups: ({})
    property var deletingIds: []
    readonly property var historyRows: makeHistoryRows(history)
    property var popup: null
    property bool centerOpen: false
    onCenterOpenChanged: {
        if (!centerOpen) return;
        const groups = historyRows.filter(row => row.type === "group");
        const collapsed = {};
        for (const group of groups.slice(1)) collapsed[group.key] = true;
        collapsedGroups = collapsed;
    }
    property bool doNotDisturb: false
    onDoNotDisturbChanged: waybarRefresh.restart()
    property bool airplaneMode: false
    property bool airplaneKnown: false
    property bool mousePresent: false
    property var mouseBattery: null
    readonly property string airplaneScript: Quickshell.env("HOME") + "/.config/swaync/scripts/airplane-mode.sh"
    function refreshAirplane() { if (!airplaneState.running && !airplaneChange.running) airplaneState.running = true; }
    function toggleAirplane() {
        if (!airplaneKnown || airplaneChange.running || airplaneState.running) return;
        airplaneChange.command = ["env", "SWAYNC_TOGGLE_STATE=" + (airplaneMode ? "false" : "true"), airplaneScript, "toggle"];
        airplaneChange.running = true;
    }
    function runButton(index) {
        const home = Quickshell.env("HOME");
        if (index === 0) {
            Quickshell.execDetached(["bash", "-c", '"$HOME/.config/swaync/scripts/changetheme.sh" && "$HOME/.config/nwg-dock-hyprland/launch.sh"']);
        } else if (index === 1) {
            Quickshell.execDetached([home + "/.config/RofiScripts/WallpaperChanger/wallrandom.sh"]);
        } else if (index === 2) {
            root.centerOpen = false;
            Quickshell.execDetached(["bash", "-c", 'hyprshot -m region -o "$HOME/Pictures/Screenshots/" | wl-copy']);
        } else if (index === 3) {
            root.centerOpen = false;
            Quickshell.execDetached(["hyprlock"]);
        } else if (index === 4) {
            root.centerOpen = false;
            Quickshell.execDetached([home + "/.config/RofiScripts/powermenu/powermenu.sh"]);
        }
    }
    function color(name, fallback) { return palette[name] || fallback; }
    function updateOuterGaps(text) {
        try {
            const parts = JSON.parse(text).css.trim().split(/\s+/).map(Number);
            if (parts.length === 4 && parts.every(n => Number.isFinite(n) && n >= 0))
                outerGaps = parts;
        } catch (error) {
            console.warn("Could not read Hyprland outer gaps:", error);
        }
    }
    function makeHistoryRows(items) {
        const groups = [];
        const byName = new Map();
        for (const item of items) {
            const name = (item.app || "").trim() || "Notification";
            const key = name.toLocaleLowerCase();
            if (!byName.has(key)) {
                const group = { key: key, name: name, icon: item.icon, items: [] };
                byName.set(key, group);
                groups.push(group);
            }
            byName.get(key).items.push(item);
        }
        const rows = [];
        for (const group of groups) {
            rows.push({ type: "group", key: group.key, name: group.name, icon: group.icon, count: group.items.length });
            for (const item of group.items) rows.push({ type: "item", groupKey: group.key, item: item });
        }
        return rows;
    }
    function toggleGroup(key) {
        const next = Object.assign({}, collapsedGroups);
        if (next[key]) delete next[key]; else next[key] = true;
        collapsedGroups = next;
    }
    function deleteNotification(id) {
        if (deletingIds.includes(id)) return;
        deletingIds = deletingIds.concat([id]);
        deleteTimer.restart();
    }
    function openNotification(item) {
        const normalize = value => (value || "").toLowerCase().replace(/\.desktop$/, "").trim();
        const desktopId = normalize(item.desktopEntry);
        const appName = normalize(item.app);
        let entry = item.desktopEntry ? DesktopEntries.byId(item.desktopEntry.replace(/\.desktop$/i, "")) : null;
        if (!entry && appName) {
            const matches = DesktopEntries.applications.values.filter(e => normalize(e.name) === appName || normalize(e.id) === appName);
            if (matches.length === 1) entry = matches[0];
        }
        const ids = [desktopId, entry ? normalize(entry.id) : "", entry ? normalize(entry.startupClass) : "", appName].filter(Boolean);
        const window = ToplevelManager.toplevels.values.find(w => ids.includes(normalize(w.appId)));
        if (window) window.activate();
        else if (entry && !entry.runInTerminal) entry.execute();
        else return false;
        root.centerOpen = false;
        root.popup = null;
        return true;
    }
    function loadColors(text) {
        const colors = {};
        const pattern = /@define-color\s+([\w-]+)\s+(#[0-9a-fA-F]{6,8})\s*;/g;
        let match;
        while ((match = pattern.exec(text)) !== null) colors[match[1]] = match[2];
        if (Object.keys(colors).length) palette = colors;
    }
    function iconSource(icon) {
        if (!icon) return "";
        if (icon.indexOf("/") === 0) return "file://" + icon;
        if (icon.indexOf(":") !== -1) return icon;
        return Quickshell.iconPath(icon, true);
    }
    function fallbackIcon(icon) {
        const name = (icon || "").toLowerCase();
        if (name.includes("headset") || name.includes("headphone")) return "󰋋";
        if (name.includes("battery")) return "󰁹";
        if (name.includes("bluetooth")) return "󰂯";
        return "󰂜";
    }
    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/colors/colors.css"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onTextChanged: root.loadColors(text())
    }
    Process {
        id: gapsProcess
        command: ["hyprctl", "-j", "getoption", "general.gaps_out"]
        running: true
        stdout: StdioCollector { id: gapsOutput; onStreamFinished: root.updateOuterGaps(text) }
        onExited: function(code) { if (code !== 0) console.warn("Could not query Hyprland outer gaps:", code); }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") gapsRefresh.restart();
        }
    }
    Timer { id: gapsRefresh; interval: 100; onTriggered: { if (!gapsProcess.running) gapsProcess.running = true; else restart(); } }
    Process {
        id: airplaneState
        command: [root.airplaneScript, "state"]
        stdout: StdioCollector { id: airplaneOutput }
        onExited: function(code) {
            root.airplaneKnown = code === 0 && (airplaneOutput.text.trim() === "true" || airplaneOutput.text.trim() === "false");
            if (root.airplaneKnown) root.airplaneMode = airplaneOutput.text.trim() === "true";
        }
    }
    Process {
        id: airplaneChange
        onExited: function(code) {
            if (code !== 0) console.warn("Could not change airplane mode, exit code:", code);
            root.refreshAirplane();
        }
    }
    Timer { interval: 5000; repeat: true; running: root.centerOpen; triggeredOnStart: true; onTriggered: root.refreshAirplane() }
    Process {
        id: mouseBatteryProcess
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/notifications/mouse-battery.py"]
        stdout: StdioCollector { id: mouseBatteryOutput }
        onExited: function(code) {
            try {
                if (code !== 0) throw new Error("battery reader exited with " + code);
                const result = JSON.parse(mouseBatteryOutput.text);
                root.mousePresent = result.present === true;
                root.mouseBattery = Number.isInteger(result.percent) && result.percent >= 0 && result.percent <= 100 ? result.percent : null;
            } catch (error) {
                root.mouseBattery = null;
                console.warn("Could not read mouse battery:", error);
            }
        }
    }
    Timer { interval: 30000; repeat: true; running: root.centerOpen; triggeredOnStart: true; onTriggered: { if (!mouseBatteryProcess.running) mouseBatteryProcess.running = true; } }
    NotificationServer {
        onNotification: function(notification) {
            const item = { id: notification.id, app: notification.appName, summary: notification.summary,
                           body: notification.body, icon: notification.appIcon, desktopEntry: notification.desktopEntry,
                           time: Qt.formatTime(new Date(), "hh:mm") };
            root.history = [item].concat(root.history.filter(n => n.id !== item.id)).slice(0, 100);
            if (!root.doNotDisturb) {
                root.popup = item;
                popupTimer.restart();
            }
        }
    }
    IpcHandler {
        target: "center"
        readonly property int count: root.history.length
        readonly property bool dnd: root.doNotDisturb
        function toggle() { root.centerOpen = !root.centerOpen; }
        function close() { root.centerOpen = false; }
        function toggleDnd() { root.doNotDisturb = !root.doNotDisturb; if (root.doNotDisturb) root.popup = null; }
    }
    Timer { id: waybarRefresh; interval: 100; onTriggered: Quickshell.execDetached(["pkill", "-SIGRTMIN+12", "waybar"]) }
    Timer { id: popupTimer; interval: 6000; onTriggered: root.popup = null }
    Timer {
        id: deleteTimer
        interval: 200
        onTriggered: {
            const ids = root.deletingIds;
            root.history = root.history.filter(n => !ids.includes(n.id));
            if (root.popup && ids.includes(root.popup.id)) root.popup = null;
            root.deletingIds = [];
        }
    }
    PanelWindow {
        id: popupWindow
        screen: Quickshell.screens.find(s => Hyprland.monitorFor(s)?.id === Hyprland.focusedMonitor?.id) ?? Quickshell.screens[0]
        anchors.top: true; anchors.right: true
        margins.top: root.outerGaps[0]; margins.right: root.outerGaps[1]
        implicitWidth: 420 * Math.max(1, root.contentScale); implicitHeight: 112 * Math.max(1, root.contentScale)
        exclusiveZone: 0; color: "transparent"
        visible: root.popup !== null && !root.centerOpen
        WlrLayershell.namespace: "notification-popup"
        WlrLayershell.layer: WlrLayer.Overlay
        Item {
            anchors.fill: parent
            clip: true
            Rectangle {
                id: popupCard
                property real dragOffset: 0
                x: dragOffset; width: parent.width; height: parent.height; radius: 18
                Behavior on dragOffset { enabled: !popupMouse.pressed; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                color: root.color("surface_container", "#1e2022")
                border.width: 1; border.color: root.color("outline_variant", "#43474e")
                RowLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 12
                    Image { id: popupIcon; Layout.preferredWidth: 36 * root.contentScale; Layout.preferredHeight: 36 * root.contentScale; source: root.popup ? root.iconSource(root.popup.icon) : ""; fillMode: Image.PreserveAspectFit; visible: status === Image.Ready }
                    Text { text: root.fallbackIcon(root.popup ? root.popup.icon : ""); visible: !popupIcon.visible; color: root.color("primary", "#aac9f2"); font.family: "JetBrains Mono Nerd Font"; font.pixelSize: root.textSize * 24 / 14 }
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter; spacing: 3
                        Text { Layout.fillWidth: true; text: root.popup ? (root.popup.app || "Notification") : ""; color: root.color("on_surface_variant", "#c3c6cf"); font.pixelSize: root.textSize * 13 / 14; elide: Text.ElideRight; textFormat: Text.PlainText }
                        Text { Layout.fillWidth: true; text: root.popup ? root.popup.summary : ""; color: root.color("primary", "#aac9f2"); font.bold: true; font.pixelSize: root.textSize * 16 / 14; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText }
                        Text { Layout.fillWidth: true; text: root.popup ? root.popup.body : ""; visible: text.length > 0; color: root.color("on_surface_variant", "#c3c6cf"); font.pixelSize: root.textSize * 12 / 14; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap; textFormat: Text.PlainText }
                    }
                }
            }
            MouseArea {
                id: popupMouse
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                property real pressX: 0
                property real pressY: 0
                property bool moved: false
                property var pressedId: null
                onPressed: function(mouse) {
                    pressX = mouse.x;
                    pressY = mouse.y;
                    moved = false;
                    pressedId = root.popup ? root.popup.id : null;
                    popupTimer.stop();
                }
                onPositionChanged: function(mouse) {
                    if (pressed && (Math.abs(mouse.x - pressX) >= 10 || Math.abs(mouse.y - pressY) >= 10)) moved = true;
                    if (pressed && root.popup && root.popup.id === pressedId)
                        popupCard.dragOffset = Math.max(0, mouse.x - pressX);
                }
                onReleased: {
                    if (root.popup && root.popup.id === pressedId) {
                        if (popupCard.dragOffset >= popupWindow.width * 0.25)
                            root.popup = null;
                        else if (!moved && root.openNotification(root.popup))
                            popupTimer.stop();
                        else
                            popupTimer.restart();
                    }
                    popupCard.dragOffset = 0;
                    pressedId = null;
                }
                onCanceled: {
                    popupCard.dragOffset = 0;
                    pressedId = null;
                    if (root.popup) popupTimer.restart();
                }
            }
            Connections {
                target: root
                function onPopupChanged() { popupCard.dragOffset = 0; }
            }
        }
    }
    PanelWindow {
        id: panel
        screen: Quickshell.screens.find(s => Hyprland.monitorFor(s)?.id === Hyprland.focusedMonitor?.id) ?? Quickshell.screens[0]
        anchors.top: true; anchors.right: true; anchors.bottom: true
        // Apply the same outer gaps to the area not reserved by Waybar.
        margins.top: root.outerGaps[0]; margins.right: root.outerGaps[1]; margins.bottom: root.outerGaps[2]
        implicitWidth: 480 * Math.max(1, root.contentScale)
        exclusiveZone: 0; color: "transparent"; visible: root.centerOpen
        WlrLayershell.namespace: "notification-center"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        Rectangle {
            anchors.fill: parent; radius: 20
            color: root.color("surface", "#121316")
            border.width: 1; border.color: root.color("outline_variant", "#43474e")
            focus: true
            Keys.onEscapePressed: root.centerOpen = false
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 20; spacing: 14
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Notifications"; Layout.fillWidth: true; color: root.color("on_surface", "#e3e2e5"); font.pixelSize: root.textSize * 19 / 14; font.bold: true }
                    Text { text: "×"; color: root.color("on_surface_variant", "#c3c6cf"); font.pixelSize: root.textSize * 26 / 14; MouseArea { anchors.fill: parent; onClicked: root.centerOpen = false } }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Repeater {
                        model: ["", "󰥶", "󰄀", "󰌾", ""]
                        Rectangle {
                            required property string modelData
                            required property int index
                            Layout.fillWidth: true; Layout.preferredHeight: 40 * Math.max(1, root.contentScale); radius: 12
                            color: buttonMouse.containsMouse ? root.color("surface_container_highest", "#333537") : root.color("surface_container", "#1e2022")
                            Text { anchors.centerIn: parent; text: parent.modelData; color: root.color("on_surface", "#e3e2e5"); font.family: "JetBrains Mono Nerd Font"; font.pixelSize: root.textSize * 19 / 14 }
                            MouseArea { id: buttonMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.runButton(parent.index) }
                        }
                    }
                }
                Repeater {
                    model: [ { icon: "󰂛", label: "Do Not Disturb" }, { icon: "󰀝", label: "Airplane Mode" } ]
                    RowLayout {
                        required property var modelData
                        required property int index
                        readonly property bool enabledState: index === 0 ? root.doNotDisturb : root.airplaneMode
                        Layout.fillWidth: true; Layout.preferredHeight: 38 * Math.max(1, root.contentScale); spacing: 12
                        Text { Layout.preferredWidth: 24 * root.contentScale; horizontalAlignment: Text.AlignHCenter; text: modelData.icon; font.family: "JetBrains Mono Nerd Font"; font.pixelSize: root.textSize * 19 / 14; color: root.color("on_surface", "#e3e2e5") }
                        Text { Layout.fillWidth: true; text: modelData.label; color: root.color("on_surface", "#e3e2e5"); font.pixelSize: root.textSize * 14 / 14 }
                        Rectangle {
                            Layout.preferredWidth: 48; Layout.preferredHeight: 26; radius: 13
                            opacity: index === 1 && (!root.airplaneKnown || airplaneChange.running) ? 0.5 : 1
                            color: parent.enabledState ? root.color("primary", "#aac9f2") : root.color("surface_container_highest", "#333537")
                            Rectangle { x: parent.parent.enabledState ? parent.width - width - 3 : 3; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 10; color: parent.parent.enabledState ? root.color("on_primary", "#0d3253") : root.color("on_surface_variant", "#c3c6cf"); Behavior on x { NumberAnimation { duration: 120 } } }
                            MouseArea { anchors.fill: parent; onClicked: { if (index === 0) { root.doNotDisturb = !root.doNotDisturb; if (root.doNotDisturb) root.popup = null; } else root.toggleAirplane(); } }
                        }
                    }
                }
                Text { text: "Devices"; visible: root.mousePresent || Bluetooth.devices.values.some(device => device.connected); color: root.color("on_surface_variant", "#c3c6cf"); font.pixelSize: root.textSize * 13 / 14 }
                RowLayout {
                    visible: root.mousePresent
                    Layout.fillWidth: true
                    Layout.preferredHeight: visible ? 30 * Math.max(1, root.contentScale) : 0
                    spacing: 10
                    Text { text: "󰍽"; Layout.preferredWidth: 24 * root.contentScale; horizontalAlignment: Text.AlignHCenter; font.family: "JetBrains Mono Nerd Font"; font.pixelSize: root.textSize * 18 / 14; color: root.color("primary", "#aac9f2") }
                    Text { Layout.fillWidth: true; text: "ARDOR GAMING Chimera"; font.pixelSize: root.textSize; color: root.color("on_surface", "#e3e2e5") }
                    Text { text: root.mouseBattery === null ? "—" : root.mouseBattery + "%"; font.pixelSize: root.textSize; color: root.color("on_surface_variant", "#c3c6cf") }
                }
                Repeater {
                    model: Bluetooth.devices
                    RowLayout {
                        required property var modelData
                        visible: modelData.connected
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? 30 * Math.max(1, root.contentScale) : 0
                        spacing: 10
                        Text {
                            text: root.fallbackIcon(modelData.icon || "bluetooth")
                            Layout.preferredWidth: 24 * root.contentScale
                            horizontalAlignment: Text.AlignHCenter
                            font.family: "JetBrains Mono Nerd Font"
                            font.pixelSize: root.textSize * 18 / 14
                            color: root.color("primary", "#aac9f2")
                        }
                        Text { Layout.fillWidth: true; text: modelData.name; elide: Text.ElideRight; textFormat: Text.PlainText; font.pixelSize: root.textSize; color: root.color("on_surface", "#e3e2e5") }
                        Text { text: modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "%" : "—"; font.pixelSize: root.textSize; color: root.color("on_surface_variant", "#c3c6cf") }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "History"; Layout.fillWidth: true; color: root.color("on_surface_variant", "#c3c6cf"); font.pixelSize: root.textSize * 13 / 14 }
                    Text { text: "Clear all"; visible: root.history.length > 0; color: root.color("primary", "#aac9f2"); font.pixelSize: root.textSize * 12 / 14; MouseArea { anchors.fill: parent; onClicked: { root.history = []; root.popup = null; } } }
                }
                Text { Layout.fillWidth: true; Layout.fillHeight: root.history.length === 0; visible: root.history.length === 0; text: "No notifications"; font.pixelSize: root.textSize; color: root.color("on_surface_variant", "#c3c6cf"); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true; visible: root.history.length > 0
                    clip: true; spacing: 0; model: root.historyRows
                    delegate: Item {
                        required property var modelData
                        width: ListView.view.width
                        height: modelData.type === "item" && root.collapsedGroups[modelData.groupKey] ? 0 : (rowLoader.item ? rowLoader.item.implicitHeight + 8 : 0)
                        clip: true
                        Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.InOutCubic } }
                        Loader {
                            id: rowLoader
                            readonly property var rowData: parent.modelData
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                            height: Math.max(0, parent.height - 8)
                            sourceComponent: rowData.type === "group" ? groupDelegate : notificationDelegate
                        }
                    }
                    Component {
                        id: groupDelegate
                        Rectangle {
                            id: groupCard
                            readonly property var row: parent.rowData
                            implicitHeight: 42 * Math.max(1, root.contentScale); radius: 12
                            color: groupMouse.containsMouse ? root.color("surface_container_highest", "#333537") : root.color("surface_container_high", "#292a2d")
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                                Image { id: groupIcon; Layout.preferredWidth: 24 * root.contentScale; Layout.preferredHeight: 24 * root.contentScale; source: root.iconSource(groupCard.row.icon); fillMode: Image.PreserveAspectFit; visible: status === Image.Ready }
                                Text { visible: !groupIcon.visible; text: root.fallbackIcon(groupCard.row.icon); color: root.color("primary", "#aac9f2"); font.family: "JetBrains Mono Nerd Font"; font.pixelSize: root.textSize * 18 / 14 }
                                Text { Layout.fillWidth: true; text: groupCard.row.name; color: root.color("on_surface", "#e3e2e5"); font.bold: true; font.pixelSize: root.textSize * 13 / 14; elide: Text.ElideRight; textFormat: Text.PlainText }
                                Text { text: groupCard.row.count; color: root.color("on_surface_variant", "#c3c6cf"); font.pixelSize: root.textSize * 12 / 14 }
                                Text { text: root.collapsedGroups[groupCard.row.key] ? "▸" : "▾"; color: root.color("on_surface_variant", "#c3c6cf"); font.pixelSize: root.textSize * 16 / 14 }
                            }
                            MouseArea { id: groupMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.toggleGroup(groupCard.row.key) }
                        }
                    }
                    Component {
                        id: notificationDelegate
                        Rectangle {
                            id: notificationCard
                            readonly property var row: parent.rowData
                            implicitHeight: content.implicitHeight + 28
                            x: root.deletingIds.includes(row.item.id) ? width : 0
                            opacity: root.deletingIds.includes(row.item.id) || root.collapsedGroups[row.groupKey] ? 0 : 1
                            radius: 14
                            clip: true
                            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.InCubic } }
                            Behavior on opacity { NumberAnimation { duration: 160 } }
                            color: root.color("surface_container", "#1e2022")
                            MouseArea { anchors.fill: parent; onClicked: root.openNotification(notificationCard.row.item) }
                            RowLayout {
                                id: content; z: 1; anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14; spacing: 12
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Item { Layout.fillWidth: true }
                                        Text { text: notificationCard.row.item.time; color: root.color("on_surface_variant", "#c3c6cf"); font.pixelSize: root.textSize * 11 / 14 }
                                    }
                                    Text { Layout.fillWidth: true; text: notificationCard.row.item.summary; font.pixelSize: root.textSize; color: root.color("on_surface", "#e3e2e5"); font.bold: true; wrapMode: Text.Wrap; textFormat: Text.PlainText }
                                    Text { Layout.fillWidth: true; visible: text.length > 0; text: notificationCard.row.item.body; font.pixelSize: root.textSize; color: root.color("on_surface_variant", "#c3c6cf"); wrapMode: Text.Wrap; textFormat: Text.PlainText }
                                }
                                Item {
                                    Layout.preferredWidth: 32 * root.contentScale
                                    Layout.preferredHeight: 32 * root.contentScale
                                    Layout.alignment: Qt.AlignVCenter
                                    Text { anchors.centerIn: parent; text: "×"; color: root.color("on_surface_variant", "#c3c6cf"); font.pixelSize: root.textSize * 25 / 14 }
                                    MouseArea { anchors.fill: parent; onClicked: root.deleteNotification(notificationCard.row.item.id) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
