{
  config,
  lib,
  pkgs,
  inputs,
  pkgs-unstable,
  pkgs-heavy,
  ...
}:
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
  rpcs3WithWolfssl = pkgs-heavy.callPackage ../pkgs/rpcs3-with-wolfssl.nix { };

  # The current upstream AppImage uses DwarFS, which appimage-run cannot unpack.
  # Run it in Steam's FHS environment and provide libcom_err from e2fsprogs.
  rpcs3Latest = pkgs.writeShellApplication {
    name = "rpcs3-latest";
    runtimeInputs = [ pkgs.steam-run ];
    text = ''
      export APPIMAGE_EXTRACT_AND_RUN=1
      export LD_LIBRARY_PATH="${
        lib.makeLibraryPath [ pkgs.e2fsprogs ]
      }''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      exec steam-run /home/landilf/Games/RPCS3/rpcs3-v0.0.42-19895-c6e96729_linux64.AppImage "$@"
    '';
  };

  # Alpaca 9.2.5 imports pandas at startup, but its nixpkgs recipe omits it.
  alpacaWithPandas =
    (pkgs-unstable.alpaca.override {
      python3Packages = pkgs-unstable.python3Packages.overrideScope (
        _: prev: {
          speechrecognition = prev.speechrecognition.overridePythonAttrs (old: {
            # These tests call the OpenAI API, unavailable in Nix build sandboxes.
            disabledTests = (old.disabledTests or [ ]) ++ [
              "test_transcribe_with_openai_whisper"
              "test_transcribe_with_specified_language"
              "test_transcribe_with_specified_prompt"
            ];
          });
        }
      );
    }).overridePythonAttrs
      (old: {
        dependencies = (old.dependencies or [ ]) ++ [ pkgs-unstable.python3Packages.pandas ];
        # Structured attributes preserve each list entry as one literal argument.
        # Expand GTK's wrapper arguments in Bash after the GTK hook has populated them.
        makeWrapperArgs = [ ];
        preFixup = (old.preFixup or "") + ''
          makeWrapperArgs+=(
            "''${gappsWrapperArgs[@]}"
            --prefix PATH : "${
              lib.makeBinPath [
                pkgs-unstable.xdg-utils
                config.services.ollama.package
              ]
            }"
          )
        '';
      });

  chatgptRegionGuard = pkgs.writeShellApplication {
    name = "chatgpt";
    runtimeInputs = [
      pkgs.curl
      pkgs.gnugrep
      pkgs.coreutils
      pkgs.libnotify
    ];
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

  lolka = pkgs.callPackage ../pkgs/lolka.nix { };
in
{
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
      appimage-run
      mangohud
      ppsspp-sdl-wayland
      protonplus
      protontricks
      rpcs3Latest
      scanmem
      winetricks
    ])
    # Expensive local builds use the separately locked nixpkgs-heavy input.
    ++ [
      rpcs3WithWolfssl
      (pkgs-heavy.whisper-cpp.override { cudaSupport = true; })
    ]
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
}
