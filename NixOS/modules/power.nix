{ pkgs, ... }:
{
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
    path = [
      pkgs.procps
      pkgs.coreutils
    ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.bash}/bin/bash /home/landilf/.config/hypr/scripts/stop_android_emulators.sh";
    };
  };

  # ASUS control daemon
  services.asusd.enable = true;
  programs.rog-control-center.enable = true;
}
