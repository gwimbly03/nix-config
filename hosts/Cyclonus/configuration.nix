{ config, pkgs, inputs, lib, self, uname, envVars, ... }:
{
  imports = [
    ./hardware-configuration.nix
    inputs.home-manager.nixosModules.home-manager
    ../../pkgs/Cyclonus/packages.nix
    ../../modules/utils/nix-secrets.nix
    ../../modules/utils/nautilus.nix
  ];

  security.nix-secrets.secrets.opencodePassword = {
    owner = uname;
    mode = "0400";
    recipients = [ "Cyclonus" "recovery" ];
  };

  time.timeZone = "America/Vancouver";

  nixpkgs.config = {
    allowUnfree = true;
    overlays = [
      (final: prev: {
        nur = import inputs.nur { nurpkgs = prev; pkgs = prev; };
      })
    ];
  };

  users = {
    groups = {
      i2c = {};
      wireshark = {};
    };

    users.${uname} = {
      isNormalUser = true;
      description = uname;
      shell = pkgs.fish;
      extraGroups = [ "wheel" "networkmanager" "audio" "video" "input" "plugdev" "bluetooth" "i2c" "wireshark" "libvirtd" ];
    };
  };

  security = {
    sudo.enable = false;
    doas = {
      enable = true;
      wheelNeedsPassword = false;
      extraRules = [{
        users = [ uname ];
        keepEnv = true;
        persist = true;
      }];
    };
  };

  home-manager = {
    extraSpecialArgs = { inherit inputs uname envVars; };
    users.${uname} = import ./home.nix;
    backupFileExtension = "bak";
  };

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    nerd-fonts._0xproto
    nerd-fonts.droid-sans-mono
    nerd-fonts.ubuntu
    nerd-fonts.mononoki 
    nerd-fonts.fira-code
    nerd-fonts.roboto-mono
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-cjk-serif
    noto-fonts-color-emoji
    material-icons
    material-symbols
    nixos-icons
    bibata-cursors
    candy-icons
  ];

  boot = {
    loader.systemd-boot.enable = true;
    loader.efi.canTouchEfiVariables = true;
    kernelPackages = pkgs.linuxPackages_zen;
    kernelModules = [ "i2c-dev" ];
    initrd.availableKernelModules = [ "i2c-dev" ];
  };

  services = {
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      wireplumber.enable = true;
    };

    power-profiles-daemon.enable = true;
    upower.enable = true;
    printing.enable = true;
    gvfs.enable = true;
    tumbler.enable = true;
    tailscale = {
      enable = true;
      useRoutingFeatures = "client";
    };

    dbus = {
      enable = true;
      packages = [ pkgs.bluez ];
    };

    xserver.enable = false;
    openssh = {
      enable = true;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = true;
      };
    };
  };

  networking = {
  hostName = "Cyclonus";

  networkmanager = {
    enable = true;
    wifi = {
      backend = "iwd";
      powersave = false;
      };
    };
  };

  hardware = {
    enableRedistributableFirmware = true;
    bluetooth.enable = true;
    graphics.enable = true;
    graphics.enable32Bit = true;
  };

  i18n = {
    defaultLocale = "en_US.UTF-8";
    extraLocaleSettings = lib.genAttrs [
      "LC_ADDRESS" "LC_IDENTIFICATION" "LC_MEASUREMENT" "LC_MONETARY"
      "LC_NAME" "LC_NUMERIC" "LC_PAPER" "LC_TELEPHONE" "LC_TIME"
    ] (_: "en_US.UTF-8");
  };

  
  virtualisation.libvirtd.enable = true;

  # if you use libvirtd on a desktop environment
  programs.virt-manager.enable = true; # can be used to manage non-local hosts as well


  programs = {
    fish.enable = true;
    wireshark = {
      enable = true;
      usbmon.enable = true;
    };
    dconf.enable = true;
    ssh.startAgent = true;
    nh = {
      enable = true;
      flake = "/home/${uname}/.nix-config";
      clean = {
        enable = true;
        extraArgs = "--keep-since 4d --keep 3";
      };
    };
  };

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
  };

  environment = {
    variables = envVars.system;
    shellAliases.sudo = "doas";
    systemPackages = with pkgs; [
      bluez tlp lm_sensors openssl nh
    ];
  };

  services.udev.packages = [ pkgs.rwedid ];
  services.udev.extraRules = ''
    SUBSYSTEM=="input", KERNEL=="event*", ATTRS{name}=="ELAN901C:00 04F3:2C4E", ENV{ID_INPUT_TOUCHSCREEN}=="1", ENV{LIBINPUT_IGNORE_DEVICE}="1"
  '';

  system.stateVersion = envVars.stateVersion;
}

