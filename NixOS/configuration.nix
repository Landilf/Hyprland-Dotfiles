{ config, pkgs, inputs, pkgs-unstable, pkgs-heavy, pkgs-ollama, system, lib, ... }:

let
  heroicWithCacheRefresh = pkgs.symlinkJoin {
    name = "heroic-with-cache-refresh-${pkgs-unstable.heroic.version}";
    paths = [ pkgs-unstable.heroic ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/heroic" --run '
        state="''${XDG_STATE_HOME:-$HOME/.local/state}/heroic-cache-version"
        cache="''${XDG_CONFIG_HOME:-$HOME/.config}/heroic/Partitions/epic"
        version="${pkgs-unstable.heroic}"
        previous=$(${pkgs.coreutils}/bin/cat "$state" 2>/dev/null || true)
        if [ "$previous" != "$version" ] && ! ${pkgs.procps}/bin/pgrep -f "[h]eroic-unwrapped-.*/share/heroic/resources/app.asar" >/dev/null; then
          if ${pkgs.coreutils}/bin/rm -rf -- "$cache/Cache" "$cache/Code Cache" && ${pkgs.coreutils}/bin/mkdir -p -- "$(dirname "$state")"; then
            printf "%s\n" "$version" > "$state"
          fi
        fi
      '
      if [ -L "$out/share/applications" ]; then
        cp -rL --no-preserve=mode "$out/share/applications" "$out/share/applications.tmp"
        rm "$out/share/applications"
        mv "$out/share/applications.tmp" "$out/share/applications"
      fi
      chmod u+w "$out/share/applications"
      for desktop in "$out"/share/applications/*.desktop; do
        [ -e "$desktop" ] || continue
        if [ -L "$desktop" ]; then
          cp --remove-destination "$(readlink -f "$desktop")" "$desktop"
        fi
        chmod u+w "$desktop"
        substituteInPlace "$desktop" --replace-fail "Exec=heroic " "Exec=$out/bin/heroic "
      done
    '';
  };
  sddmAstronautHyprlandKathTheme = pkgs.stdenvNoCC.mkDerivation {
    pname = "sddm-astronaut-theme-hyprland-kath";
    version = "1";
    dontUnpack = true;

    installPhase = ''
      mkdir -p "$out/share/sddm/themes"
      cp -r "${pkgs.sddm-astronaut}/share/sddm/themes/sddm-astronaut-theme" "$out/share/sddm/themes/"
      mv "$out/share/sddm/themes/sddm-astronaut-theme" "$out/share/sddm/themes/sddm-astronaut-theme-hyprland-kath"
      chmod -R u+w "$out/share/sddm/themes/sddm-astronaut-theme-hyprland-kath"
      substituteInPlace "$out/share/sddm/themes/sddm-astronaut-theme-hyprland-kath/metadata.desktop" \
        --replace "ConfigFile=Themes/astronaut.conf" "ConfigFile=Themes/hyprland_kath.conf"
    '';
  };

  # RPCS3 still expects the old wolfSSL ABI, so we wrap it in a tiny local package.
  rpcs3WithWolfssl = pkgs-heavy.callPackage ./pkgs/rpcs3-with-wolfssl.nix { };

  # The current upstream AppImage uses DwarFS, which appimage-run cannot unpack.
  # Run it in Steam's FHS environment and provide libcom_err from e2fsprogs.
  rpcs3Latest = pkgs.writeShellApplication {
    name = "rpcs3-latest";
    runtimeInputs = [ pkgs.steam-run ];
    text = ''
      export APPIMAGE_EXTRACT_AND_RUN=1
      export LD_LIBRARY_PATH="${lib.makeLibraryPath [ pkgs.e2fsprogs ]}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      exec steam-run /home/landilf/Games/RPCS3/rpcs3-v0.0.42-19895-c6e96729_linux64.AppImage "$@"
    '';
  };

  # Alpaca 9.2.5 imports pandas at startup, but its nixpkgs recipe omits it.
  alpacaWithPandas =
    (pkgs-unstable.alpaca.override {
      python3Packages = pkgs-unstable.python3Packages.overrideScope (_: prev: {
        speechrecognition = prev.speechrecognition.overridePythonAttrs (old: {
          # These tests call the OpenAI API, unavailable in Nix build sandboxes.
          disabledTests = (old.disabledTests or [ ]) ++ [
            "test_transcribe_with_openai_whisper"
            "test_transcribe_with_specified_language"
            "test_transcribe_with_specified_prompt"
          ];
        });
      });
    }).overridePythonAttrs (old: {
      dependencies = (old.dependencies or [ ]) ++ [ pkgs-unstable.python3Packages.pandas ];
      # Structured attributes preserve each list entry as one literal argument.
      # Expand GTK's wrapper arguments in Bash after the GTK hook has populated them.
      makeWrapperArgs = [ ];
      preFixup = (old.preFixup or "") + ''
        makeWrapperArgs+=(
          "''${gappsWrapperArgs[@]}"
          --prefix PATH : "${lib.makeBinPath [ pkgs-unstable.xdg-utils config.services.ollama.package ]}"
        )
      '';
    });

  chatgptRegionGuard = pkgs.writeShellApplication {
    name = "chatgpt";
    runtimeInputs = [ pkgs.curl pkgs.gnugrep pkgs.coreutils pkgs.libnotify ];
    text = ''
      # Match the Codex shell guard, including refusing an unknown region.
      country="$(curl --connect-timeout 3 --max-time 8 --silent --show-error --fail \
        https://www.cloudflare.com/cdn-cgi/trace | grep '^loc=' | cut -d= -f2 || true)"
      if [ -z "$country" ]; then
        message='ChatGPT не запущен: не удалось определить страну внешнего IP.'
      elif [ "$country" = RU ]; then
        message='ChatGPT не запущен: внешний IP определяется как RU. Включи VPN в Throne.'
      else
        exec ${lib.getExe pkgs-unstable.chatgpt} "$@"
      fi
      echo "$message" >&2
      notify-send 'ChatGPT' "$message" || true
      exit 1
    '';
  };

  chatgptWithRegionGuard = pkgs.symlinkJoin {
    name = "chatgpt-with-region-guard-${pkgs-unstable.chatgpt.version}";
    paths = [ pkgs-unstable.chatgpt ];
    postBuild = ''
      ln -sfn ${lib.getExe chatgptRegionGuard} "$out/bin/chatgpt"
      for desktop in "$out"/share/applications/*.desktop; do
        [ -f "$desktop" ] || continue
        cp --remove-destination "$(readlink -f "$desktop")" "$desktop"
        chmod u+w "$desktop"
        sed -i -E "s|^(Exec=)[^ ]+|\\1$out/bin/chatgpt|" "$desktop"
      done
    '';
  };

  # Throne starts this helper for TUN mode. Keep the privileged binary separate
  # from the launcher so NixOS can apply CAP_NET_ADMIN through its wrapper.
  throneWithWrappedCore = pkgs-unstable.throne.overrideAttrs (old: {
    # Throne uses unstable Qt; load the matching qt6ct plugin for Matugen colours.
    buildInputs = (old.buildInputs or [ ]) ++ [ pkgs-unstable.kdePackages.qt6ct ];
    postInstall = (old.postInstall or "") + ''
      mv "$out/share/throne/ThroneCore" "$out/share/throne/ThroneCore.real"
      cat > "$out/share/throne/ThroneCore" <<'EOF'
      #!${pkgs.runtimeShell}
      exec /run/wrappers/bin/throne-core "$@"
      EOF
      chmod +x "$out/share/throne/ThroneCore"
    '';
  });

  lolka = pkgs.callPackage ./pkgs/lolka.nix { };

in
{

  imports = [
    ./hardware-configuration.nix
  ];

  # Bootloader
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 5;
  boot.loader.timeout = 0;
  boot.loader.efi.canTouchEfiVariables = true;

  # Use latest kernel
  boot.kernelPackages = pkgs.linuxPackages;

  # Time Settings
  time.hardwareClockInLocalTime = false;
  services.timesyncd.enable = true;

  # Boot customization
  boot.plymouth = {
    enable = true;
    themePackages = [ pkgs.adi1090x-plymouth-themes ];
    theme = "lone";
  };

  boot.kernelParams = [ "quiet" "splash" "boot.shell_on_fail" "loglevel=3" "rd.systemd.show_status=false" "rd.udev.log_level=0" "udev.log_priority=0" "resume=UUID=c0428711-04a3-4adf-998d-d88af1d26e71" ];
  boot.resumeDevice = "/dev/disk/by-uuid/c0428711-04a3-4adf-998d-d88af1d26e71";
  boot.consoleLogLevel = 0;
  boot.initrd.verbose = false;
  boot.initrd.kernelModules = [ "amdgpu" ];

  # Networking
  networking.hostName = "nix-btw";
  networking.networkmanager.enable = true;
  networking.networkmanager.wifi.powersave = false;
  networking.firewall.enable = true;
  networking.firewall.trustedInterfaces = [ "docker0" "winapps0" "ztu7tomnvx" ];
  # Discover wireless ADB devices via mDNS on the Wi-Fi interface.
  networking.firewall.interfaces.wlp4s0.allowedUDPPorts = [ 5353 ];
  # LocalSend port exception
  networking.firewall.allowedTCPPorts = [ 53317 ];
  networking.firewall.allowedUDPPorts = [ 53317 ];

  # Hibernation when closing the laptop lid
  services.logind.settings.Login = {
    HandleLidSwitch = "hibernate";
    HandleLidSwitchExternalPower = "hibernate";
  };

  # Some firmware restores the panel at a brighter level after hibernation.
  # Reapply the exact raw level captured immediately before hibernation.
  environment.etc."systemd/system-sleep/restore-hibernate-brightness" = {
    mode = "0755";
    source = pkgs.writeShellScript "restore-hibernate-brightness" ''
      state_file=/run/hibernate-backlight-level
      brightnessctl=${pkgs.brightnessctl}/bin/brightnessctl
      cat=${pkgs.coreutils}/bin/cat
      rm=${pkgs.coreutils}/bin/rm
      sleep=${pkgs.coreutils}/bin/sleep

      case "$1:$2" in
        pre:hibernate)
          "$brightnessctl" get > "$state_file" 2>/dev/null || true
          ;;
        post:hibernate)
          if [ -s "$state_file" ]; then
            brightness=$("$cat" "$state_file")
            "$sleep" 1
            "$brightnessctl" set "$brightness" >/dev/null 2>&1 || true
            # Firmware may overwrite the backlight while the panel and DPMS
            # finish resuming, so reapply the saved level once more.
            "$sleep" 3
            "$brightnessctl" set "$brightness" >/dev/null 2>&1 || true
            "$rm" -f "$state_file"
          fi
          ;;
      esac
    '';
  };

  # Free the emulator's VM memory before every hibernation path, including
  # manual hibernation and lid-close hibernation handled by logind.
  systemd.services.stop-android-emulators-before-hibernate = {
    description = "Stop Android Emulator before hibernation";
    requiredBy = [
      "systemd-hibernate.service"
      "systemd-hybrid-sleep.service"
      "systemd-suspend-then-hibernate.service"
    ];
    before = [
      "systemd-hibernate.service"
      "systemd-hybrid-sleep.service"
      "systemd-suspend-then-hibernate.service"
    ];
    path = [ pkgs.procps pkgs.coreutils ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.bash}/bin/bash /home/landilf/.config/hypr/scripts/stop_android_emulators.sh";
    };
  };

  # ASUS control daemon
  services.asusd.enable = true;
  programs.rog-control-center.enable = true;
  
  programs.throne = {
    enable = true;
    package = throneWithWrappedCore;
    tunMode.enable = true;
  };

  security.wrappers."throne-core".source = lib.mkForce "${throneWithWrappedCore}/share/throne/ThroneCore.real";

  # ZeroTierOne Settings
  services.zerotierone.enable = true;

  # RPCS3 memory lock fix
  security.pam.loginLimits = [
    { domain = "@users"; type = "soft"; item = "memlock"; value = "unlimited"; }
    { domain = "@users"; type = "hard"; item = "memlock"; value = "unlimited"; }
  ];
  
  # KDE Connect Configuration
  programs.kdeconnect.package = pkgs.kdePackages.kdeconnect-kde;
  programs.kdeconnect.enable = true;

  # Localization
  time.timeZone = "Europe/Moscow";
  i18n.defaultLocale = "ru_RU.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "ru_RU.UTF-8";
    LC_IDENTIFICATION = "ru_RU.UTF-8";
    LC_MEASUREMENT = "ru_RU.UTF-8";
    LC_MONETARY = "ru_RU.UTF-8";
    LC_NAME = "ru_RU.UTF-8";
    LC_NUMERIC = "ru_RU.UTF-8";
    LC_PAPER = "ru_RU.UTF-8";
    LC_TELEPHONE = "ru_RU.UTF-8";
    LC_TIME = "ru_RU.UTF-8";
  };

  # Keyboard
  services.xserver.xkb = {
    layout = "us,ru";
    variant = "";
  };
  console.keyMap = "us";

  # User account
  users.users.landilf = {
    isNormalUser = true;
    description = "Landilf";
    extraGroups = [ "networkmanager" "wheel" "docker" "video" "input" "kvm" "adbusers" ];
    shell = pkgs.fish;
  };

  # SwayOSD udev rules
  services.udev.packages = [ pkgs.swayosd ];

  # Home Manager
  home-manager.useUserPackages = true;
  home-manager.useGlobalPkgs = true;
  home-manager.backupFileExtension = "backup";

  # System-wide settings
  nixpkgs.config.allowUnfree = true;
  zramSwap = {
    enable = true;
    # zram-generator accepts only positive priorities. Keep zram below the
    # disk-backed swap so hibernation can still build its image there.
    priority = 1;
  };

  # Desktop Environment
  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };

  programs.dconf.enable = true;
  
  # Shell (required for user shell)
  programs.fish.enable = true;

  # SSH configuration
  programs.ssh.startAgent = true;
  services.openssh = {
    enable = true;
    startWhenNeeded = true;
    openFirewall = false;
    listenAddresses = [ { addr = "10.84.43.195"; port = 22; } ];
    settings = {
      AllowUsers = [ "landilf" ];
      PermitRootLogin = "no";
      PasswordAuthentication = true;
      KbdInteractiveAuthentication = false;
    };
  };
  # Listen only on the ZeroTier address without waiting for its interface at boot.
  # BindToDevice would block sockets.target before ZeroTier can start networking.
  systemd.sockets.sshd.socketConfig = {
    FreeBind = true;
  };
  networking.firewall.interfaces.ztu7tomnvx.allowedTCPPorts = [ 22 ];

  # Java configuration
  programs.java = {
    enable = true;
    package = pkgs.jdk25;
  };

  # Allow Android SDK binaries like adb to run natively on NixOS.
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc
      zlib
    ];
  };

  # Run AppImages installed by ArtCraft Launcher directly from ~/Applications.
  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  # Enable tmux to share persistent terminal sessions between the laptop and Shellink.
  programs.tmux.enable = true;

  # Docker configuration
  virtualisation.docker = {
    enable = true;
    daemon.settings = {
      "userland-proxy" = true;
      "iptables" = true;
    };
  };
  
  # Gaming
  programs.steam = {
    enable = true;
    gamescopeSession.enable = false;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
  };
  programs.gamescope = {
    enable = true;
    package = pkgs.gamescope;
  };

  # Flatpak
  services.flatpak.enable = false;

  # Hardware
  hardware.bluetooth.enable = true;
  # Airplane mode is session-only: restore radios at every boot.
  systemd.services.restore-radios-after-boot = {
    description = "Restore wireless radios after reboot";
    wantedBy = [ "multi-user.target" ];
    wants = [ "NetworkManager.service" "bluetooth.service" ];
    after = [ "NetworkManager.service" "bluetooth.service" ];
    serviceConfig.Type = "oneshot";
    script = ''
      ${pkgs.networkmanager}/bin/nmcli radio all on
      ${pkgs.bluez}/bin/bluetoothctl power on || true
    '';
  };
  hardware.cpu.amd.updateMicrocode = true;
  hardware.enableAllFirmware = true;
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      nvidia-vaapi-driver
      libva-vdpau-driver
      libvdpau-va-gl
    ];
  };
  hardware.opentabletdriver = {
    enable = false;
  };

  # NVIDIA + AMD Prime
  services.xserver.videoDrivers = [ "amdgpu" "nvidia" ];
  hardware.nvidia-container-toolkit.enable = true;
  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = true;
    powerManagement.finegrained = false;
    open = false;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.production;

    prime = {
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };
      nvidiaBusId = "PCI:1:0:0";
      amdgpuBusId = "PCI:54:0:0";
    };
  };

  # Run local models through the discrete NVIDIA GPU when available.
  services.ollama = {
    enable = true;
    models = "/var/lib/ollama/models";
    host = "0.0.0.0";
    openFirewall = true;
    package = pkgs-ollama.ollama-cuda;
    environmentVariables = {
      OLLAMA_CONTEXT_LENGTH = "8192";
      OLLAMA_FLASH_ATTENTION = "1";
      OLLAMA_KV_CACHE_TYPE = "q8_0";
    };
  };

  # Audio
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    wireplumber.enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
  # Avoid the earbuds' coarse Bluetooth hardware volume steps in A2DP.
  services.pipewire.wireplumber.extraConfig."10-realme-software-volume" = {
    "monitor.bluez.rules" = [
      {
        matches = [ { "device.name" = "bluez_card.B0_38_E2_A0_7F_87"; } ];
        actions.update-props."bluez5.hw-volume" = [ "hfp_ag" "hsp_ag" "a2dp_source" ];
      }
    ];
  };
  # Avoid delaying shutdown for 90 seconds if PipeWire hangs while stopping.
  systemd.user.services.pipewire.serviceConfig.TimeoutStopSec = "5s";

  # Display Manager
  services.displayManager.sddm = {
    enable = true;
    theme = "sddm-astronaut-theme-hyprland-kath";
    wayland.enable = true;
    extraPackages = with pkgs; [ 
      kdePackages.qtmultimedia
      kdePackages.qtsvg
      kdePackages.qtvirtualkeyboard
      kdePackages.qtbase
    ]; 
  };

  # XDG Portal
  xdg.portal = {
    enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-hyprland
      xdg-desktop-portal-gtk
    ];
  };
  
  # GVFS for trash support in file managers
  services.gvfs.enable = true;

  # Allowed insecure packages
  nixpkgs.config.permittedInsecurePackages = [
    "pnpm-10.29.2"
  ];

  # System packages: groups are for organization; flake inputs control updates.
  environment.systemPackages = 
    (with pkgs-unstable; [
      alpacaWithPandas
      antigravity-cli
      chatgptWithRegionGuard
      codex
      easyeffects
      freerdp
      obsidian
      yandex-music
      zerotierone
    ])
    ++ [ heroicWithCacheRefresh ]
    # Gaming, emulators, and compatibility.
    ++ (with pkgs; [
      inputs.prism-cracked.packages.${config.nixpkgs.hostPlatform.system}.prismlauncher
      appimage-run mangohud ppsspp-sdl-wayland protonplus protontricks
      rpcs3Latest scanmem winetricks
    ])
    # Expensive local builds use the separately locked nixpkgs-heavy input.
    ++ [ rpcs3WithWolfssl (pkgs-heavy.whisper-cpp.override { cudaSupport = true; }) ]
    # Desktop integration, themes, and hardware tools.
    ++ (with pkgs; [
      inputs.matugen.packages.${config.nixpkgs.hostPlatform.system}.default
      alsa-plugins
      asusctl
      baobab
      bluez
      bubblewrap
      flameshot
      font-awesome
      xorg-server
      gnome-themes-extra
      kdePackages.kstatusnotifieritem
      kdePackages.qt6ct
      libnotify
      libqalculate
      libsForQt5.qt5ct
      lolka
      localsend
      mission-center
      playerctl
      powertop
      sddm-astronaut
      sddmAstronautHyprlandKathTheme
      scrcpy
      wayvnc
      wev
      xrandr
    ])
    # Media, downloads, and communication.
    ++ (with pkgs; [
      librewolf
      shotcut
      tenacity
      transmission_4-gtk
      yt-dlp
    ])
    # Development, containers, and command-line tools.
    ++ (with pkgs; [
      chromedriver
      docker
      docker-compose
      fzf
      killall
      lazydocker
      lazygit
      neo
      nix-search-tv
      nvd
      p7zip
      unrar
      tmux
      tree
      vim
    ]);

  # Codex CLI expects a system bubblewrap at /usr/bin/bwrap.
  systemd.tmpfiles.rules = [
    "L+ /usr/bin/bwrap - - - - ${pkgs.bubblewrap}/bin/bwrap"
  ];

  # Fonts
  fonts.packages = with pkgs; [ 
    noto-fonts
    adwaita-fonts
    nerd-fonts.jetbrains-mono 
    noto-fonts-cjk-sans
  ];
  
  # Udev Settings

  # Teevolution Terra
 services.udev.extraRules = ''
    # Flydigi Direwolf 4: USB XInput and configuration HID interface.
    SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="045e", ATTR{idProduct}=="028e", ATTR{manufacturer}=="Flydigi", ATTR{product}=="*Direwolf 4*", GROUP="users", MODE="0660", TAG+="uaccess"
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="04b4", ATTRS{idProduct}=="2412", ATTRS{manufacturer}=="Flydigi", ATTRS{product}=="*Direwolf 4*", GROUP="users", MODE="0660", TAG+="uaccess"

    # ARDOR Chimera receiver: allow the active desktop user to read battery reports.
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="25a7", ATTRS{idProduct}=="fa7c", GROUP="users", MODE="0660", TAG+="uaccess"

    # Teevolution Terra
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3554", ATTRS{idProduct}=="f523", MODE="0666", TAG+="uaccess"
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3554", ATTRS{idProduct}=="f522", MODE="0666", TAG+="uaccess" 

    # Wooting One Legacy
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="ff01", MODE="0666", TAG+="uaccess"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="ff01", MODE="0666", TAG+="uaccess"

    # Wooting One update mode
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="2402", MODE="0666", TAG+="uaccess"

    # Wooting Two Legacy
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="ff02", MODE="0666", TAG+="uaccess"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="ff02", MODE="0666", TAG+="uaccess"

    # Wooting Two update mode
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="03eb", ATTRS{idProduct}=="2403", MODE="0666", TAG+="uaccess"

    # Generic Wooting devices
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="31e3", MODE="0666", TAG+="uaccess"
    SUBSYSTEM=="usb", ATTRS{idVendor}=="31e3", MODE="0666", TAG+="uaccess"
  '';

  # Nix optimization
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 7d";
  };

  # Nix settings
  nix.settings.auto-optimise-store = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  system.stateVersion = "25.11";
}
