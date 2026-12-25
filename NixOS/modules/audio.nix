{ ... }:
{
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
        actions.update-props."bluez5.hw-volume" = [
          "hfp_ag"
          "hsp_ag"
          "a2dp_source"
        ];
      }
    ];
  };
  # Avoid delaying shutdown for 90 seconds if PipeWire hangs while stopping.
  systemd.user.services.pipewire.serviceConfig.TimeoutStopSec = "5s";
}
