import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root
    property var palette: ({})
    property int selectedIndex: 6
    property bool menuOpen: false
    property int powerIndex: 0
    readonly property var powerItems: [
        { icon: "󰐥", label: "Power off", command: ["poweroff"] },
        { icon: "󰜉", label: "Reboot", command: ["reboot"] },
        { icon: "󰒲", label: "Suspend", command: ["systemctl", "suspend"] },
        { icon: "󰜗", label: "Hibernate", command: ["systemctl", "hibernate"] },
        { icon: "󰌾", label: "Lock", command: ["hyprlock"] },
        { icon: "󰀄", label: "Log out", command: ["sh", "-c", "hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"] }
    ]
    function choosePower(index) {
        if (index < 0 || index >= powerItems.length) return;
        menuOpen = false;
        Quickshell.execDetached(powerItems[index].command);
    }
    property double lastNavigationTime: 0
    property bool suppressHoverSelection: false
    property bool changingPage: false
    Timer { id: hoverReset; interval: 250; onTriggered: root.suppressHoverSelection = false }
    Timer { id: pageAnimationReset; interval: 0; onTriggered: root.changingPage = false }
    readonly property string scripts: Quickshell.env("HOME") + "/.config/RofiScripts/"
    property string page: "main"
    property var pageSelections: ({})
    readonly property string home: Quickshell.env("HOME")
    readonly property var mainItems: [
        { icon: "", label: "Apps Launcher", page: "applications" },
        { icon: "󰅌", label: "Clipboard", command: [scripts + "Clipboard/Clipboard.sh"] },
        { icon: "", label: "Emojis", command: [scripts + "Emojis/Emojis.sh"] },
        { icon: "", label: "Recording", page: "recording" },
        { icon: "", label: "Settings", page: "settings" },
        { icon: "", label: "System", page: "system" }
    ]
    function edit(path) {
        return ["sh", "-c", 'root=$(git -C "$(dirname "$1")" rev-parse --show-toplevel 2>/dev/null) && exec codium --reuse-window "$root" "$1"; exec codium --reuse-window "$1"', "menu", home + path];
    }
    property string touchpadLabel: "Touchpad while typing: …"
    property string profileLabel: "Power mode: …"
    property string refreshLabel: "Refresh rate: …"
    property string resolutionLabel: "Resolution: …"
    property var applicationItems: []
    property var wallpaperItems: []
    property string wallpaperError: ""
    property string wallpaperMode: "dark"
    readonly property bool gridPage: page === "applications" || page === "wallpaperPicker"
    readonly property int gridColumns: page === "wallpaperPicker" ? 3 : 4
    readonly property int gridPageSize: page === "wallpaperPicker" ? 6 : 16
    Process {
        id: wallpaperProcess
        command: ["python3", root.scripts + "Launcher/wallpapers.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    root.wallpaperError = data.error || "";
                    root.wallpaperMode = data.mode || "dark";
                    root.wallpaperItems = data.files.map(name => ({ label: name, wallpaper: name, image: "file://" + encodeURIComponent(data.directory + "/" + name).replace(/%2F/gi, "/") }));
                    if (root.page === "wallpaperPicker") { root.changingPage = true; pageAnimationReset.restart(); root.filter(); }
                } catch (error) { root.wallpaperError = "Не удалось загрузить обои"; }
            }
        }
        onExited: function(code) { if (code !== 0 && !root.wallpaperError) root.wallpaperError = "Не удалось загрузить обои"; }
    }
    property var appHistory: ({})
    readonly property string historyPath: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/quickshell-menu/app-history.json"
    Process { command: ["python3", root.scripts + "Launcher/app_history.py", "load"]; running: true; onExited: historyFile.reload() }
    FileView {
        id: historyFile
        path: root.historyPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onTextChanged: {
            if (!text().trim()) return;
            try { root.appHistory = JSON.parse(text()); } catch (error) { console.warn("Cannot load application history:", error); }
        }
    }
    readonly property var pages: ({
        main: mainItems,
        recording: [
            { icon: "←", label: "Back", page: "main" },
            { icon: "", label: "Open Recordings Folder", command: ["bash", home + "/.config/hypr/scripts/obs_recording.sh", "--open-dir"] },
            { icon: "", label: "Record Monitor", command: ["bash", home + "/.config/hypr/scripts/obs_recording.sh", "--start-monitor"] },
            { icon: "", label: "Stop Recording", command: ["bash", home + "/.config/hypr/scripts/obs_recording.sh", "--stop"] }
        ],
        settings: [
            { icon: "←", label: "Back", page: "main" },
            { icon: "󰥛", label: "Animations", page: "animations" },
            { icon: "", label: "Color Scheme", page: "colors" },
            { icon: "󰘇", label: "Decorations", page: "decorations" },
            { icon: "󰍽", label: "Input", page: "input" },
            { icon: "󰓅", label: "Performance", page: "performance" },
            { icon: "", label: "Wallpapers", page: "wallpapers" },
            { icon: "", label: "Waybar", page: "waybar" }
        ],
        animations: [
            { icon: "←", label: "Back", page: "settings" },
            { icon: "", label: "Horizontal Animations", command: [scripts + "Animations/Horizontal/horizontal.sh"] },
            { icon: "", label: "Vertical Animations", command: [scripts + "Animations/Vertical/vertical.sh"] }
        ],
        colors: [
            { icon: "←", label: "Back", page: "settings" },
            { icon: "", label: "Dark Mode", command: ["sh", "-c", '"$1" && "$2"', "menu", scripts + "Dark-Light-Mode/Dark/dark.sh", home + "/.config/nwg-dock-hyprland/launch.sh"] },
            { icon: "", label: "Light Mode", command: ["sh", "-c", '"$1" && "$2"', "menu", scripts + "Dark-Light-Mode/Light/light.sh", home + "/.config/nwg-dock-hyprland/launch.sh"] }
        ],
        decorations: [
            { icon: "←", label: "Back", page: "settings" },
            { icon: "", label: "Gentle Round", command: [scripts + "Rounding/RoundingThemes/10px/softround.sh"] },
            { icon: "", label: "Round", command: [scripts + "Rounding/RoundingThemes/20px/round.sh"] },
            { icon: "", label: "Square", command: [scripts + "Rounding/RoundingThemes/0px/pointy.sh"] }
        ],
        waybar: [
            { icon: "←", label: "Back", page: "settings" },
            { icon: "", label: "Beam", command: ["sh", "-c", '"$1" & "$2"', "menu", scripts + "Waybars/WaybarThemes/bar/bar.sh", scripts + "Waybars/WaybarThemes/bar/launch.sh"] }
        ],
        input: [
            { icon: "←", label: "Back", page: "settings" },
            { icon: "󰌌", label: "Keyboard", page: "keyboard" },
            { icon: "󰍽", label: "Touchpad while typing", action: "touchpad" }
        ],
        keyboard: [
            { icon: "←", label: "Back", page: "input" },
            { icon: "", label: "Breathe", action: "keyboard:Breathe" },
            { icon: "", label: "Pulse", action: "keyboard:Pulse" },
            { icon: "", label: "RainbowCycle", action: "keyboard:RainbowCycle" },
            { icon: "", label: "RainbowWave", action: "keyboard:RainbowWave" },
            { icon: "", label: "Static", action: "keyboard:Static" }
        ],
        performance: [
            { icon: "←", label: "Back", page: "settings" },
            { icon: "󰓅", label: "Power mode", action: "profile" },
            { icon: "󰍹", label: "Refresh rate", action: "refresh" },
            { icon: "󰍹", label: "Resolution", action: "resolution" }
        ],
        wallpapers: [
            { icon: "←", label: "Back", page: "settings" },
            { icon: "", label: "Random Wallpapers", command: [scripts + "WallpaperChanger/wallrandom.sh"] },
            { icon: "󰌧", label: "Select Wallpaper", page: "wallpaperPicker" }
        ],
        hyprland: [
            { icon: "←", label: "Back", page: "system" },
            { icon: "󰥛", label: "Animations", command: edit("/.config/hypr/lua/animations.lua") },
            { icon: "󱓞", label: "Autostart", command: edit("/.config/hypr/lua/autostart.lua") },
            { icon: "󰘇", label: "Decoration", command: edit("/.config/hypr/lua/look_and_feel.lua") },
            { icon: "󰪫", label: "Environment", command: edit("/.config/uwsm/env-hyprland") },
            { icon: "󰍽", label: "Input", command: edit("/.config/hypr/lua/input.lua") },
            { icon: "󰌌", label: "Keybindings", command: edit("/.config/hypr/lua/keybinds.lua") },
            { icon: "", label: "Look and Feel", command: edit("/.config/hypr/lua/look_and_feel.lua") },
            { icon: "󰍹", label: "Monitors", command: edit("/.config/hypr/lua/monitors.lua") },
            { icon: "", label: "Permissions", command: edit("/.config/hypr/lua/permissions.lua") },
            { icon: "", label: "Plugins", command: edit("/.config/hypr/lua/plugins.lua") },
            { icon: "", label: "Programs", command: edit("/.config/hypr/lua/programs.lua") },
            { icon: "󰆍", label: "Scripts", page: "scripts" },
            { icon: "", label: "Windows and Workspaces", command: edit("/.config/hypr/lua/windows_and_workspaces.lua") }
        ],
        nixos: [
            { icon: "←", label: "Back", page: "system" },
            { icon: "", label: "Configuration", command: edit("/Hyprland-Dotfiles/NixOS/configuration.nix") },
            { icon: "", label: "Flake", command: edit("/Hyprland-Dotfiles/NixOS/flake.nix") },
            { icon: "󰋜", label: "Home Manager", command: edit("/Hyprland-Dotfiles/NixOS/home.nix") }
        ],
        scripts: [
            { icon: "←", label: "Back", page: "hyprland" },
            { icon: "󰃠", label: "Brightness", command: edit("/.config/hypr/scripts/brightness_control.sh") },
            { icon: "󰥔", label: "Idle Timers", command: edit("/.config/hypr/hypridle.conf") },
            { icon: "󰕾", label: "Sound", command: edit("/.config/hypr/scripts/volume_control.sh") }
        ],
        system: [
            { icon: "←", label: "Back", page: "main" },
            { icon: "", label: "Hyprland", page: "hyprland" },
            { icon: "", label: "NixOS", page: "nixos" }
        ]
    })
    readonly property var parents: ({ applications: "main", wallpaperPicker: "wallpapers", recording: "main", settings: "main", system: "main", animations: "settings", colors: "settings", decorations: "settings", waybar: "settings", input: "settings", keyboard: "input", performance: "settings", wallpapers: "settings", hyprland: "system", nixos: "system", scripts: "hyprland" })
    readonly property var items: page === "applications" ? applicationItems : (page === "wallpaperPicker" ? wallpaperItems : (pages[page] || mainItems))
    property var filteredItems: mainItems
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() {
            if (root.page !== "applications") return;
            applicationsRefresh.restart();
        }
    }
    Timer {
        id: applicationsRefresh
        interval: 50
        onTriggered: {
            if (root.page !== "applications") return;
            const selected = root.filteredItems[root.selectedIndex];
            const selectedId = selected && selected.entry ? selected.entry.id : "";
            root.changingPage = true;
            pageAnimationReset.restart();
            root.loadApplications();
            root.filter();
            if (selectedId) {
                const index = root.filteredItems.findIndex(item => item.entry && item.entry.id === selectedId);
                if (index >= 0) root.selectedIndex = index;
            }
        }
    }
    function loadApplications() {
        const apps = DesktopEntries.applications.values.filter(entry => !entry.noDisplay && entry.name && entry.command.length)
            .sort((a, b) => (appHistory[b.id] || 0) - (appHistory[a.id] || 0) || a.name.localeCompare(b.name));
        applicationItems = apps.map(entry => ({
            icon: "", label: entry.name, entry: entry,
            searchText: [entry.name, entry.genericName, entry.comment, entry.id].concat(entry.keywords).join(" ").toLowerCase()
        }));
    }
    function refreshStatus() {
        if (!statusProcess.running) {
            statusProcess.command = ["python3", scripts + "Launcher/status.py"];
            statusProcess.running = true;
        }
    }
    function runAction(action) {
        if (action.startsWith("keyboard:")) {
            Quickshell.execDetached([scripts + "Keyboard/Keyboard.sh", "--apply", action.substring(9)]);
            return;
        }
        if (statusProcess.running) return;
        statusProcess.command = ["python3", scripts + "Launcher/status.py", action];
        statusProcess.running = true;
    }
    Process {
        id: statusProcess
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    root.touchpadLabel = data.touchpad;
                    root.profileLabel = data.profile;
                    root.refreshLabel = data.refresh;
                    root.resolutionLabel = data.resolution;
                    if (search.text.trim()) {
                        const selected = root.selectedIndex;
                        root.changingPage = true;
                        pageAnimationReset.restart();
                        root.filter();
                        root.selectedIndex = Math.min(selected, root.filteredItems.length - 1);
                    }
                } catch (error) { console.warn("Cannot load menu status:", error); }
            }
        }
    }
    function setPage(next, restore) {
        changingPage = true;
        pageAnimationReset.restart();
        if (next !== page && selectedIndex >= 0 && filteredItems[selectedIndex])
            pageSelections[page] = filteredItems[selectedIndex].label;
        suppressHoverSelection = true;
        hoverReset.restart();
        if (next === "input") touchpadLabel = "Touchpad while typing: …";
        if (next === "performance") {
            profileLabel = "Power mode: …";
            refreshLabel = "Refresh rate: …";
            resolutionLabel = "Resolution: …";
        }
        if (next === "applications") loadApplications();
        if (next === "wallpaperPicker") {
            wallpaperItems = [];
            wallpaperError = "";
            if (!wallpaperProcess.running) wallpaperProcess.running = true;
        }
        page = next;
        search.text = "";
        filter();
        if (restore && pageSelections[next]) {
            const index = filteredItems.findIndex(item => item.label === pageSelections[next]);
            if (index >= 0) selectedIndex = index;
        }
        if (next === "input" || next === "performance") refreshStatus();
    }
    function color(key, fallback) { return palette[key.replace(/-/g, "_")] || fallback; }
    function displayLabel(item) {
        switch (item.action) {
        case "touchpad": return touchpadLabel;
        case "profile": return profileLabel;
        case "refresh": return refreshLabel;
        case "resolution": return resolutionLabel;
        default: return item.label;
        }
    }
    function filter() {
        const query = search.text.toLowerCase().trim();
        // Reset the view before replacing its model, even if the new selection
        // has the same index as on the previous page.
        selectedIndex = -1;
        filteredItems = items.filter(item => (item.searchText || displayLabel(item).toLowerCase()).includes(query));
        selectedIndex = filteredItems.length ? (query || gridPage ? 0 : Math.min(page === "main" ? 6 : 1, filteredItems.length - 1)) : -1;
    }
    function move(delta) {
        if (!filteredItems.length) return;
        const next = ((selectedIndex + delta) % filteredItems.length + filteredItems.length) % filteredItems.length;
        if (gridPage && Math.floor(next / gridPageSize) !== Math.floor(selectedIndex / gridPageSize)) {
            changingPage = true;
            pageAnimationReset.restart();
        }
        selectedIndex = next;
    }
    function moveApplicationPage(delta) {
        const pageCount = Math.ceil(filteredItems.length / gridPageSize);
        if (!pageCount) return;
        const currentPage = Math.floor(selectedIndex / gridPageSize);
        const nextPage = (currentPage + delta + pageCount) % pageCount;
        if (nextPage !== currentPage) {
            changingPage = true;
            pageAnimationReset.restart();
        }
        selectedIndex = Math.min(nextPage * gridPageSize + selectedIndex % gridPageSize, filteredItems.length - 1);
    }
    function choose(index) {
        if (index < 0 || index >= filteredItems.length) return;
        const item = filteredItems[index];
        if (item.page) { setPage(item.page, item.page === parents[page]); return; }
        if (item.wallpaper) {
            menuOpen = false;
            Quickshell.execDetached(["python3", scripts + "Launcher/wallpapers.py", "--apply", wallpaperMode, item.wallpaper]);
            return;
        }
        if (item.entry) {
            menuOpen = false;
            Quickshell.execDetached(["python3", scripts + "Launcher/app_history.py", "record", item.entry.id]);
            if (item.entry.runInTerminal) {
                const command = ["kitty"];
                if (item.entry.workingDirectory) command.push("--directory", item.entry.workingDirectory);
                Quickshell.execDetached(command.concat(item.entry.command));
            } else item.entry.execute();
            return;
        }
        if (item.action) { runAction(item.action); return; }
        menuOpen = false;
        Quickshell.execDetached(item.command);
    }
    function toggle() {
        menuOpen = !menuOpen;
        if (menuOpen) {
            setPage("main");
            search.forceActiveFocus();
        }
    }
    IpcHandler {
        target: "menu"
        function toggle() { root.toggle(); }
        function toggleApplications() {
            if (root.menuOpen && root.page === "applications") {
                root.menuOpen = false;
            } else {
                root.menuOpen = true;
                root.setPage("applications");
                search.forceActiveFocus();
            }
        }
        function toggleWallpapers() {
            if (root.menuOpen && root.page === "wallpaperPicker") root.menuOpen = false;
            else { root.menuOpen = true; root.setPage("wallpaperPicker"); search.forceActiveFocus(); }
        }
        function togglePower() {
            if (root.menuOpen && root.page === "power") root.menuOpen = false;
            else { root.page = "power"; root.powerIndex = 0; root.menuOpen = true; powerFocus.forceActiveFocus(); }
        }
        function showPage(name: string) {
            if (!root.pages[name] && name !== "applications" && name !== "wallpaperPicker") return;
            root.menuOpen = true;
            root.setPage(name);
            search.forceActiveFocus();
        }
    }
    FileView {
        path: Quickshell.env("HOME") + "/.config/colors/colors.css"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onTextChanged: {
            const result = {};
            const pattern = /@define-color\s+([\w-]+)\s+(#[0-9a-fA-F]{6,8})\s*;/g;
            let match;
            while ((match = pattern.exec(text())) !== null) result[match[1]] = match[2];
            if (Object.keys(result).length) root.palette = result;
        }
    }
    PanelWindow {
        screen: Quickshell.screens.find(s => Hyprland.monitorFor(s)?.id === Hyprland.focusedMonitor?.id) ?? Quickshell.screens[0]
        implicitWidth: Math.min(root.page === "wallpaperPicker" ? 1500 : (root.page === "applications" ? 1000 : 592), screen ? screen.width - 40 : 1500)
        implicitHeight: Math.min(root.gridPage ? 820 : (root.page === "main" ? 605 : 682), screen ? screen.height - 40 : 820)
        color: "transparent"
        visible: root.menuOpen && root.page !== "power"
        WlrLayershell.namespace: "main-menu"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        Rectangle {
            anchors.fill: parent
            radius: 20
            color: root.color("surface", "#121316")
            ColumnLayout {
                anchors.fill: parent; anchors.leftMargin: 26; anchors.rightMargin: 26; anchors.topMargin: 32; anchors.bottomMargin: 32; spacing: 26
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 65; radius: 12
                    color: root.color("surface-container", "#1e2022")
                    Text { id: searchIcon; x: 18; anchors.verticalCenter: parent.verticalCenter; text: ""; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 28; color: root.color("secondary", "#aac9f2") }
                    Text {
                        id: pageIndicator
                        anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                        visible: root.gridPage && root.filteredItems.length > 0
                        text: (Math.floor(root.selectedIndex / root.gridPageSize) + 1) + " / " + Math.ceil(root.filteredItems.length / root.gridPageSize)
                        color: root.color("secondary", "#aac9f2"); font.pixelSize: 16
                    }
                    TextInput {
                        id: search
                        anchors.left: searchIcon.right; anchors.right: pageIndicator.visible ? pageIndicator.left : parent.right; anchors.leftMargin: 12; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
                        focus: true; clip: true; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 28
                        cursorDelegate: Item { width: 0 }
                        color: root.color("secondary", "#aac9f2")
                        selectionColor: root.color("primary", "#aac9f2")
                        selectedTextColor: root.color("on-primary", "#0d3253")
                        onTextChanged: root.filter()
                        Text { anchors.verticalCenter: parent.verticalCenter; visible: !search.text; text: "Search..."; font.family: search.font.family; font.pixelSize: search.font.pixelSize; color: root.color("secondary", "#aac9f2") }
                        Keys.onPressed: function(event) {
                            if (event.key === Qt.Key_Escape) { root.menuOpen = false; event.accepted = true; }
                            else if (root.gridPage && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) { root.moveApplicationPage(event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1); event.accepted = true; }
                            else if (event.key === Qt.Key_Left && root.page === "applications") { root.move(-1); event.accepted = true; }
                            else if (event.key === Qt.Key_Left && root.page === "wallpaperPicker") { if (event.modifiers & Qt.AltModifier) root.setPage("wallpapers", true); else root.move(-1); event.accepted = true; }
                            else if (event.key === Qt.Key_Left) { if (root.page === "main") root.menuOpen = false; else root.setPage(root.parents[root.page], true); event.accepted = true; }
                            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                                const now = Date.now();
                                if (!event.isAutoRepeat || now - root.lastNavigationTime >= 60) {
                                    root.move((event.key === Qt.Key_Up ? -1 : 1) * (root.gridPage ? root.gridColumns : 1));
                                    root.lastNavigationTime = now;
                                }
                                event.accepted = true;
                            }
                            else if (event.key === Qt.Key_Right && root.gridPage) { root.move(1); event.accepted = true; }
                            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Right) { root.choose(root.selectedIndex); event.accepted = true; }
                        }
                    }
                }
                Item {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    Text { anchors.centerIn: parent; visible: !root.filteredItems.length; text: root.page === "wallpaperPicker" && root.wallpaperError ? root.wallpaperError : (root.page === "wallpaperPicker" && wallpaperProcess.running ? "Loading..." : "No results!"); color: root.color("error", "#ffb4ab"); font.pixelSize: 16 }
                    ListView {
                        visible: !root.gridPage
                        anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 5; clip: true; spacing: 12
                        model: root.gridPage ? [] : root.filteredItems
                        boundsBehavior: Flickable.StopAtBounds
                        currentIndex: root.selectedIndex
                        highlightFollowsCurrentItem: true
                        highlightMoveDuration: root.changingPage ? 0 : 140
                        highlightResizeDuration: 0
                        highlight: Rectangle {
                            radius: 18
                            color: root.color("surface-container-highest", "#333537")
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
                                    Text { anchors.centerIn: parent; visible: appIcon.status !== Image.Ready; text: modelData.entry ? "" : (modelData.icon || ""); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 28; color: root.color("secondary", "#aac9f2") }
                                }
                                Text { Layout.fillWidth: true; text: root.displayLabel(modelData); elide: Text.ElideRight; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 28; color: root.color("secondary", "#aac9f2") }
                            }
                            MouseArea {
                                id: mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                property point lastPointer: Qt.point(0, 0)
                                onEntered: lastPointer = mapToGlobal(mouseX, mouseY)
                                onPositionChanged: function(event) {
                                    const pointer = mapToGlobal(event.x, event.y);
                                    if (!root.suppressHoverSelection && (pointer.x !== lastPointer.x || pointer.y !== lastPointer.y))
                                        root.selectedIndex = index;
                                    lastPointer = pointer;
                                }
                                onClicked: root.choose(index)
                            }
                        }
                    }
                    GridView {
                        id: appsGrid
                        visible: root.gridPage
                        anchors.fill: parent; clip: true
                        cellWidth: width / root.gridColumns; cellHeight: height / (root.page === "wallpaperPicker" ? 2 : 4)
                        readonly property int pageNumber: Math.max(0, Math.floor(root.selectedIndex / root.gridPageSize))
                        model: root.gridPage ? root.filteredItems.slice(pageNumber * root.gridPageSize, pageNumber * root.gridPageSize + root.gridPageSize) : []
                        currentIndex: root.selectedIndex < 0 ? -1 : root.selectedIndex % root.gridPageSize
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: false
                        highlightFollowsCurrentItem: true
                        highlightMoveDuration: root.changingPage ? 0 : 140
                        highlight: Rectangle {
                            width: appsGrid.cellWidth - 10; height: appsGrid.cellHeight - 10; radius: 18
                            color: root.color("surface-container-highest", "#333537")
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
                                Text { anchors.horizontalCenter: parent.horizontalCenter; visible: !modelData.wallpaper && gridIcon.status !== Image.Ready; text: ""; color: root.color("secondary", "#aac9f2"); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 36 }
                                Text { width: parent.width; text: modelData.label; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; color: root.color("secondary", "#aac9f2"); font.family: "JetBrainsMono Nerd Font Propo"; font.pixelSize: 28 }
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                property point lastPointer: Qt.point(0, 0)
                                onEntered: lastPointer = mapToGlobal(mouseX, mouseY)
                                onPositionChanged: function(event) {
                                    const pointer = mapToGlobal(event.x, event.y);
                                    if (!root.suppressHoverSelection && (pointer.x !== lastPointer.x || pointer.y !== lastPointer.y))
                                        root.selectedIndex = appsGrid.pageNumber * root.gridPageSize + index;
                                    lastPointer = pointer;
                                }
                                onWheel: function(wheel) {
                                    const delta = wheel.angleDelta.y || wheel.angleDelta.x;
                                    if (delta !== 0) root.move(delta < 0 ? 1 : -1);
                                    wheel.accepted = true;
                                }
                                onClicked: root.choose(appsGrid.pageNumber * root.gridPageSize + index)
                            }
                        }
                    }
                }
            }
        }
    }
    PanelWindow {
        id: powerWindow
        screen: Quickshell.screens.find(s => Hyprland.monitorFor(s)?.id === Hyprland.focusedMonitor?.id) ?? Quickshell.screens[0]
        implicitWidth: Math.min(1500, screen ? screen.width - 40 : 1500)
        implicitHeight: Math.min(240, screen ? screen.height - 40 : 240)
        visible: root.menuOpen && root.page === "power"
        color: "transparent"
        WlrLayershell.namespace: "power-menu"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        Rectangle {
            anchors.fill: parent; radius: 20
            color: root.color("surface", "#121316")
            Item {
                id: powerFocus
                anchors.fill: parent; focus: true
                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Escape) root.menuOpen = false;
                    else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                        const now = Date.now();
                        if (!event.isAutoRepeat || now - root.lastNavigationTime >= 60) {
                            const delta = event.key === Qt.Key_Left || event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier)) ? -1 : 1;
                            root.powerIndex = (root.powerIndex + delta + root.powerItems.length) % root.powerItems.length;
                            root.lastNavigationTime = now;
                        }
                    }
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.choosePower(root.powerIndex);
                    else return;
                    event.accepted = true;
                }
                Rectangle {
                    x: 24 + root.powerIndex * (width + powerRow.spacing); y: 24
                    width: (powerFocus.width - 48 - 20) / 6; height: powerFocus.height - 48; radius: 18
                    color: root.color("surface-container-highest", "#333537")
                    Behavior on x { enabled: powerWindow.visible; NumberAnimation { duration: 140 } }
                }
                Row {
                    id: powerRow
                    anchors.fill: parent; anchors.margins: 24; spacing: 4
                    Repeater {
                        model: root.powerItems
                        delegate: Item {
                            required property var modelData
                            required property int index
                            width: (powerFocus.width - 48 - 20) / 6; height: powerFocus.height - 48
                            Text { anchors.centerIn: parent; text: modelData.icon; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: Math.min(120, parent.width * 0.62); color: root.color("secondary", "#aac9f2") }
                            MouseArea {
                                anchors.fill: parent; hoverEnabled: true
                                property point lastPointer: Qt.point(0, 0)
                                onEntered: lastPointer = mapToGlobal(mouseX, mouseY)
                                onPositionChanged: function(event) {
                                    const pointer = mapToGlobal(event.x, event.y);
                                    if (pointer.x !== lastPointer.x || pointer.y !== lastPointer.y) root.powerIndex = index;
                                    lastPointer = pointer;
                                }
                                onClicked: root.choosePower(index)
                            }
                        }
                    }
                }
            }
        }
    }
}
