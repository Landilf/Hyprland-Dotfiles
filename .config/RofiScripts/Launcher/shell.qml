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
    MenuModel {
        id: menuModel
        home: root.home
        scripts: root.scripts
    }
    readonly property var parents: menuModel.parents
    readonly property var pages: menuModel.pages
    readonly property var mainItems: menuModel.mainItems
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
                    if (menu.searchField.text.trim()) {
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
        menu.searchField.text = "";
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
        const query = menu.searchField.text.toLowerCase().trim();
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
            menu.searchField.forceActiveFocus();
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
                menu.searchField.forceActiveFocus();
            }
        }
        function toggleWallpapers() {
            if (root.menuOpen && root.page === "wallpaperPicker") root.menuOpen = false;
            else { root.menuOpen = true; root.setPage("wallpaperPicker"); menu.searchField.forceActiveFocus(); }
        }
        function togglePower() {
            if (root.menuOpen && root.page === "power") root.menuOpen = false;
            else { root.page = "power"; root.powerIndex = 0; root.menuOpen = true; power.focusMenu(); }
        }
        function showPage(name: string) {
            if (!root.pages[name] && name !== "applications" && name !== "wallpaperPicker") return;
            root.menuOpen = true;
            root.setPage(name);
            menu.searchField.forceActiveFocus();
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
    MenuWindow {
        id: menu
        controller: root
        loadingWallpapers: wallpaperProcess.running
    }
    PowerMenu {
        id: power
        controller: root
    }
}
