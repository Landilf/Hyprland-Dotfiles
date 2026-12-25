{ config, pkgs, ... }:
{
  # Firefox with pywalfox
  programs.firefox = {
    enable = true;
    configPath = "${config.xdg.configHome}/mozilla/firefox";
    nativeMessagingHosts = [ pkgs.pywalfox-native ];
    languagePacks = [ "ru" ];
    policies.Preferences = {
      # Nautilus can need over one second to activate through FileManager1.
      # Wait for ShowItems instead of opening Downloads through the fallback.
      "widget.gtk.file-manager-show-items-timeout-ms" = 3000;
    };
  };

  # Chromium
  programs.chromium.enable = true;

  # VSCodium defaults
  xdg.configFile."VSCodium/User/settings.json".text = builtins.toJSON {
    "python.defaultInterpreterPath" =
      "${config.home.homeDirectory}/ProgrammingSoftware/PythonVenv/bin/python";
    "security.workspace.trust.untrustedFiles" = "open";
    "git.decorations.enabled" = true;
    "git.autoRepositoryDetection" = "subFolders";
    "git.openRepositoryInParentFolders" = "always";
    "scm.diffDecorations" = "all";
  };

  # Git configuration (add your details)
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "Landilf";
        email = "vladrumin4@gmail.com";
      };
    };
  };

  # OBS for screen recording
  programs.obs-studio = {
    enable = true;
    plugins = with pkgs.obs-studio-plugins; [
      obs-pipewire-audio-capture
      obs-gstreamer
      obs-vkcapture
    ];
    package = pkgs.obs-studio.override {
      cudaSupport = true;
    };
  };

  # Video Player
  programs.mpv = {
    enable = true;
  };
}
