{
  lib,
  pkgs,
  pkgs-unstable,
  ...
}:
let
  # Throne starts this helper for TUN mode. Keep the privileged binary separate
  # from the launcher so NixOS can apply CAP_NET_ADMIN through its wrapper.
  throneWithWrappedCore = pkgs-unstable.throne.overrideAttrs (old: {
    # Throne uses unstable Qt; load the matching qt6ct plugin for Matugen colours.
    buildInputs = (old.buildInputs or [ ]) ++ [ pkgs-unstable.kdePackages.qt6ct ];
    postInstall = (old.postInstall or "") + ''
      mv "$out/share/throne/ThroneCore" "$out/share/throne/ThroneCore.real"
      cat > "$out/share/throne/ThroneCore" <<'EOF'
      #!${pkgs.runtimeShell}
      exec /run/wrappers/bin/ThroneCore "$@"
      EOF
      chmod +x "$out/share/throne/ThroneCore"
    '';
  });
in
{
  # Networking
  networking.hostName = "nix-btw";
  networking.networkmanager.enable = true;
  networking.networkmanager.wifi.powersave = false;
  networking.firewall.enable = true;
  networking.firewall.trustedInterfaces = [
    "docker0"
    "winapps0"
    "ztu7tomnvx"
  ];
  # Discover wireless ADB devices via mDNS on the Wi-Fi interface.
  networking.firewall.interfaces.wlp4s0.allowedUDPPorts = [ 5353 ];
  # LocalSend port exception
  networking.firewall.allowedTCPPorts = [ 53317 ];
  networking.firewall.allowedUDPPorts = [ 53317 ];

  programs.throne = {
    enable = true;
    package = throneWithWrappedCore;
    tunMode.enable = true;
  };

  security.wrappers."ThroneCore".source =
    lib.mkForce "${throneWithWrappedCore}/share/throne/ThroneCore.real";

  # ZeroTierOne Settings
  services.zerotierone.enable = true;

  # SSH configuration
  programs.ssh.startAgent = true;
  services.openssh = {
    enable = true;
    startWhenNeeded = true;
    openFirewall = false;
    listenAddresses = [
      {
        addr = "10.84.43.195";
        port = 22;
      }
    ];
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

  # Hardware
  hardware.bluetooth.enable = true;
  # Airplane mode is session-only: restore radios at every boot.
  systemd.services.restore-radios-after-boot = {
    description = "Restore wireless radios after reboot";
    wantedBy = [ "multi-user.target" ];
    wants = [
      "NetworkManager.service"
      "bluetooth.service"
    ];
    after = [
      "NetworkManager.service"
      "bluetooth.service"
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      ${pkgs.networkmanager}/bin/nmcli radio all on
      ${pkgs.bluez}/bin/bluetoothctl power on || true
    '';
  };
}
