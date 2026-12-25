import QtQuick

QtObject {
    required property string home
    required property string scripts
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
}
