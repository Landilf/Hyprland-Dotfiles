{ config, inputs, ... }:
{
  imports = [
    inputs.qs-vpets.homeModules.default
    ./home/packages.nix
    ./home/quickshell.nix
    ./home/desktop.nix
    ./home/programs.nix
    ./home/fish.nix
    ./home/services.nix
    ./home/kitty.nix
  ];

  home.stateVersion = "25.11";
  home.username = "landilf";
  home.homeDirectory = "/home/landilf";

  home.sessionVariables = {
    ANDROID_HOME = "${config.home.homeDirectory}/ProgrammingSoftware/Android/Sdk";
    ANDROID_SDK_ROOT = "${config.home.homeDirectory}/ProgrammingSoftware/Android/Sdk";
    ANDROID_USER_HOME = "${config.home.homeDirectory}/.android";
    ANDROID_EMULATOR_HOME = "${config.home.homeDirectory}/.android";
    ANDROID_AVD_HOME = "${config.home.homeDirectory}/.android/avd";
    # Avoid waiting on an unavailable IPv6 localhost when the adb server restarts.
    ADB_SERVER_SOCKET = "tcp:127.0.0.1:5037";
  };
}
