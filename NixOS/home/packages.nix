{ lib, pkgs, ... }:
let
  flydigiLinux = pkgs.callPackage ../pkgs/flydigi-linux.nix { };
  jetbrainsVmOptions = pkgs.writeText "jetbrains.vmoptions" ''
          -javaagent:/home/landilf/ProgrammingSoftware/JetBrains/jetbra/ja-netfilter.jar=jetbrains 
          --add-opens=java.base/jdk.internal.org.objectweb.asm=ALL-UNNAMED 
          --add-opens=java.base/jdk.internal.org.objectweb.asm.tree=ALL-UNNAMED
    	  '';

  # JetBrains IDEA wrapper
  ideaVersion = "2025.2.6.1";
  ideaUltimatePinned = pkgs.intellij-idea.overrideAttrs (_old: {
    version = ideaVersion;
    src = pkgs.fetchurl {
      url = "https://download.jetbrains.com/idea/ideaIU-${ideaVersion}.tar.gz";
      hash = "sha256-TOix8nLmQn3nCYmk5BQFSGuXxO8urN3Zv70bv5EtP7I=";
    };
  });
  ideaUltimateWrapped = ideaUltimatePinned.overrideAttrs (old: {
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.makeWrapper ];
    postFixup = (old.postFixup or "") + ''
      	        if [ -x "$out/bin/idea-ultimate" ]; then
      	          wrapProgram "$out/bin/idea-ultimate" --set IDEA_VM_OPTIONS "${jetbrainsVmOptions}"
      	        fi

      	        if [ -x "$out/bin/idea" ]; then
      	          wrapProgram "$out/bin/idea" --set IDEA_VM_OPTIONS "${jetbrainsVmOptions}"
      	        fi
      	      '';
  });

  # JetBrains PyCharm wrapper
  pycharmVersion = "2025.2.6.1";
  pycharmPinned = pkgs.pycharm.overrideAttrs (_old: {
    version = pycharmVersion;
    src = pkgs.fetchurl {
      url = "https://download.jetbrains.com/python/pycharm-${pycharmVersion}.tar.gz";
      hash = "sha256-OT7zpi34LbwI4g+RUyS/SYu/KJX+gtb3kOO4U96Psqc=";
    };
  });
  pycharmBase = pycharmPinned;
  pycharmWrapped = pycharmBase.overrideAttrs (old: {
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.makeWrapper ];
    postFixup = (old.postFixup or "") + ''
      for bin in "$out/bin/pycharm" "$out/bin/pycharm-community" "$out/bin/pycharm-professional"; do
        if [ -x "$bin" ]; then
          wrapProgram "$bin" --set PYCHARM_VM_OPTIONS "${jetbrainsVmOptions}"
        fi
      done
    '';
  });

  # WinApps launches FreeRDP on the host, outside the Docker VM. Keep a
  # runaway RDP client from taking down the whole graphical session.
  winappsRdpLimited = pkgs.writeShellScriptBin "winapps-rdp-limited" ''
    exec ${pkgs.systemd}/bin/systemd-run --user --scope --quiet --collect \
      --property=MemoryHigh=1G \
      --property=MemoryMax=2G \
      /run/current-system/sw/bin/xfreerdp "$@"
  '';
in
{
  # User-specific packages
  home.packages =
    with pkgs;
    lib.mkAfter [
      flydigiLinux
      qalculate-qt
      (pkgs.callPackage ../pkgs/artcraft-launcher.nix { })
      (pkgs.callPackage ../pkgs/snowhush.nix { })
      winappsRdpLimited
      # Local menu scripts need Python's standard library; project dependencies
      # live in the Jupyter and ReviewAnalyzer containers.
      python3
      adw-gtk3
      android-studio
      (writeShellScriptBin "android-studio-rofi" ''
        export QT_QPA_PLATFORM=xcb
        export ANDROID_HOME="$HOME/ProgrammingSoftware/Android/Sdk"
        export ANDROID_SDK_ROOT="$ANDROID_HOME"
        export ANDROID_USER_HOME="$HOME/.android"
        export ANDROID_EMULATOR_HOME="$HOME/.android"
        export ANDROID_AVD_HOME="$HOME/.android/avd"
        export ADB_SERVER_SOCKET=tcp:127.0.0.1:5037
        export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
        ${pkgs.systemd}/bin/systemctl --user start sdk-adb.service || exit 1
        exec android-studio "$@"
      '')
      ani-cli
      asciiquarium-transparent
      blueman
      brightnessctl
      cava
      cbonsai
      cliphist
      dconf-editor
      decibels
      discord
      drawio
      eza
      file-roller
      gimp
      git
      gnome-clocks
      grim
      gthumb
      hypridle
      hyprlock
      hyprpicker
      hyprpolkitagent
      hyprshot
      hyprsunset
      imv
      ideaUltimateWrapped
      jq
      kdePackages.kamera
      nautilus
      nitch
      nwg-dock-hyprland
      nwg-look
      obs-cmd
      pamixer
      pavucontrol
      pycharmWrapped
      pywalfox-native
      quickshell
      qt6.qtwayland
      slurp
      socat
      stow
      swaynotificationcenter
      awww
      telegram-desktop
      tesseract
      unimatrix
      wtype
      vscodium
      waybar
      wl-clip-persist
      wl-clipboard
      yazi
      zenity
    ];
}
