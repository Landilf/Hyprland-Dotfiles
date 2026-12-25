{ pkgs, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./modules/networking.nix
    ./modules/power.nix
    ./modules/peripherals.nix
    ./modules/desktop.nix
    ./modules/gaming.nix
    ./modules/graphics.nix
    ./modules/audio.nix
    ./modules/docker.nix
    ./modules/ollama.nix
    ./modules/packages.nix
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

  boot.kernelParams = [
    "quiet"
    "splash"
    "boot.shell_on_fail"
    "loglevel=3"
    "rd.systemd.show_status=false"
    "rd.udev.log_level=0"
    "udev.log_priority=0"
    "resume=UUID=c0428711-04a3-4adf-998d-d88af1d26e71"
  ];
  boot.resumeDevice = "/dev/disk/by-uuid/c0428711-04a3-4adf-998d-d88af1d26e71";
  boot.consoleLogLevel = 0;
  boot.initrd.kernelModules = [ "amdgpu" ];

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
    extraGroups = [
      "networkmanager"
      "wheel"
      "docker"
      "video"
      "input"
      "kvm"
      "adbusers"
    ];
    shell = pkgs.fish;
  };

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

  # Shell (required for user shell)
  programs.fish.enable = true;

  hardware.cpu.amd.updateMicrocode = true;
  hardware.enableAllFirmware = true;

  # Nix optimization
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 7d";
  };

  # Nix settings
  nix.settings.auto-optimise-store = true;
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  system.stateVersion = "25.11";
}
