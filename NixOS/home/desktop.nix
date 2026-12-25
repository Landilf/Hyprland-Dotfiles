{ config, ... }:
{
  # mimeApps
  xdg.mimeApps.enable = true;

  # Throne is started once by Hyprland, which places it on special:magic.
  # This override prevents the duplicate XDG autostart invocation.
  xdg.configFile."autostart/Throne.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Hidden=true
  '';

  # Replace the manually-created launcher with a managed one. Its process is
  # intentionally kept outside the Hyprland cgroup by winapps-rdp-limited.
  xdg.dataFile."applications/windows.desktop" = {
    force = true;
    text = ''
      [Desktop Entry]
      Type=Application
      Name=Windows
      Exec=winapps-rdp-limited /v:127.0.0.1 /u:landilf /p:2891 /cert:ignore /auth-pkg-list:none,ntlm /sound /microphone /drive:home,/home/landilf /w:1920 /h:1080 /dynamic-resolution /wm-class:xfreerdp
      Icon=windows
      Terminal=false
      Categories=Network;RemoteAccess;
      StartupNotify=true
    '';
  };

  # Keep XDG downloads aligned with the existing English-named directory.
  # Home Manager makes user-dirs.dirs immutable, so locale updates cannot
  # recreate an unused Russian-named Downloads folder.
  xdg.userDirs = {
    enable = true;
    createDirectories = false;
    setSessionVariables = false;
    download = "${config.home.homeDirectory}/Downloads";
  };

  xdg.mimeApps.defaultApplications = {

    # Images
    "image/jpeg" = [ "imv.desktop" ];
    "image/png" = [ "imv.desktop" ];
    "image/gif" = [ "firefox.desktop" ];
    "image/webp" = [ "org.gnome.eog.desktop" ];
    "image/heif" = [ "imv.desktop" ];

    # Text / Code
    "text/plain" = [ "codium.desktop" ];
    "text/css" = [ "codium.desktop" ];
    "application/x-shellscript" = [ "codium.desktop" ];
    "application/x-zerosize" = [ "codium.desktop" ];
    "text/html" = [ "firefox.desktop" ];

    # Browser handlers
    "x-scheme-handler/http" = [ "firefox.desktop" ];
    "x-scheme-handler/https" = [ "firefox.desktop" ];
    "application/pdf" = [ "firefox.desktop" ];

    # Office files: use the stable desktop IDs maintained by ArtCraft Launcher.
    "application/msword" = [ "ai.storyteller.wordcraft.desktop" ];
    "application/vnd.openxmlformats-officedocument.wordprocessingml.document" = [
      "ai.storyteller.wordcraft.desktop"
    ];
    "application/vnd.openxmlformats-officedocument.wordprocessingml.template" = [
      "ai.storyteller.wordcraft.desktop"
    ];
    "application/vnd.ms-word.document.macroEnabled.12" = [ "ai.storyteller.wordcraft.desktop" ];
    "application/rtf" = [ "ai.storyteller.wordcraft.desktop" ];
    "text/rtf" = [ "ai.storyteller.wordcraft.desktop" ];
    "application/vnd.oasis.opendocument.text" = [ "ai.storyteller.wordcraft.desktop" ];

    "application/vnd.ms-excel" = [ "ai.storyteller.gridcraft.desktop" ];
    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" = [
      "ai.storyteller.gridcraft.desktop"
    ];
    "application/vnd.openxmlformats-officedocument.spreadsheetml.template" = [
      "ai.storyteller.gridcraft.desktop"
    ];
    "application/vnd.ms-excel.sheet.macroEnabled.12" = [ "ai.storyteller.gridcraft.desktop" ];
    "application/vnd.oasis.opendocument.spreadsheet" = [ "ai.storyteller.gridcraft.desktop" ];
    "text/csv" = [ "ai.storyteller.gridcraft.desktop" ];

    "application/vnd.ms-powerpoint" = [ "ai.storyteller.deckcraft.desktop" ];
    "application/vnd.openxmlformats-officedocument.presentationml.presentation" = [
      "ai.storyteller.deckcraft.desktop"
    ];
    "application/vnd.openxmlformats-officedocument.presentationml.template" = [
      "ai.storyteller.deckcraft.desktop"
    ];
    "application/vnd.openxmlformats-officedocument.presentationml.slideshow" = [
      "ai.storyteller.deckcraft.desktop"
    ];
    "application/vnd.ms-powerpoint.presentation.macroEnabled.12" = [
      "ai.storyteller.deckcraft.desktop"
    ];

    # Audio
    "audio/mpeg" = [ "org.gnome.Decibels.desktop" ];

    # File manager
    "inode/directory" = [ "org.gnome.Nautilus.desktop" ];

    # Video
    "video/mp4" = [ "mpv.desktop" ];
    "video/x-matroska" = [ "mpv.desktop" ];
    "video/webm" = [ "mpv.desktop" ];
    "video/ogg" = [ "mpv.desktop" ];
    "video/quicktime" = [ "mpv.desktop" ];
    "video/x-flv" = [ "mpv.desktop" ];
    "video/x-msvideo" = [ "mpv.desktop" ];
    "video/x-ms-wmv" = [ "mpv.desktop" ];
    "video/mpeg" = [ "mpv.desktop" ];
  };

  # Android Studio Emulator fix
  xdg.desktopEntries.android-studio = {
    name = "Android Studio (stable channel)";
    comment = "The official Android IDE";
    categories = [
      "Development"
      "IDE"
    ];
    # Force XWayland for Qt-based tools like the Android Emulator, and make sure
    # Android Studio and the emulator agree on SDK/adb paths.
    exec = "android-studio-rofi";
    icon = "android-studio";
    startupNotify = true;
    terminal = false;
    settings = {
      StartupWMClass = "jetbrains-studio";
    };
  };

  xdg.desktopEntries.rpcs3-latest = {
    name = "RPCS3 0.0.42";
    genericName = "PlayStation 3 Emulator";
    comment = "An open-source PlayStation 3 emulator/debugger written in C++.";
    categories = [
      "Game"
      "Emulator"
    ];
    exec = "rpcs3-latest";
    icon = "rpcs3";
    terminal = false;
    startupNotify = true;
    settings = {
      Keywords = "PS3;Playstation;";
      StartupWMClass = "rpcs3";
    };
  };

  # Keep a stable desktop entry for launcher history and ranking.
  # Keep the same desktop id, but disable DBus activation so launches are
  # tracked like a normal app entry.
  xdg.desktopEntries."org.telegram.desktop" = {
    name = "Telegram";
    comment = "New era of messaging";
    categories = [
      "Chat"
      "Network"
      "InstantMessaging"
      "Qt"
    ];
    exec = "Telegram -- %U";
    icon = "org.telegram.desktop";
    terminal = false;
    startupNotify = true;
    settings = {
      StartupWMClass = "TelegramDesktop";
      DBusActivatable = "false";
    };
  };
}
