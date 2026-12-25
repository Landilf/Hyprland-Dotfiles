{ config, pkgs, ... }:
{
  # SwayOSD service
  services.swayosd.enable = true;

  # Bluetooth media buttons
  systemd.user.services.mpris-proxy = {
    Unit = {
      Description = "Bluetooth MPRIS Proxy";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.bluez}/bin/mpris-proxy";
      Restart = "on-failure";
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  systemd.user.services.sdk-adb = {
    Unit = {
      Description = "Android SDK adb server";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      # Override ADB_SERVER_SOCKET for the listener: adb cannot bind a named host.
      ExecStart = "${config.home.homeDirectory}/ProgrammingSoftware/Android/Sdk/platform-tools/adb -L tcp:5037 nodaemon server";
      ExecStartPost = "${pkgs.coreutils}/bin/timeout 10 ${pkgs.bash}/bin/bash -c 'until ${config.home.homeDirectory}/ProgrammingSoftware/Android/Sdk/platform-tools/adb -H 127.0.0.1 start-server; do sleep 0.1; done'";
      Restart = "always";
      RestartSec = 2;
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # KDE Connect configuration
  services.kdeconnect = {
    package = pkgs.kdePackages.kdeconnect-kde;
    enable = true;
    indicator = true;
  };
}
