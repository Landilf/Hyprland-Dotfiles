{ pkgs, ... }:
{
  # RPCS3 memory lock fix
  security.pam.loginLimits = [
    {
      domain = "@users";
      type = "soft";
      item = "memlock";
      value = "unlimited";
    }
    {
      domain = "@users";
      type = "hard";
      item = "memlock";
      value = "unlimited";
    }
  ];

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
}
