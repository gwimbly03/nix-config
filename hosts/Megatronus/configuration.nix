{ config, pkgs, inputs, lib, self, uname, envVars, ... }:

{
  imports = [
    ./hardware-configuration.nix
    inputs.local-ai.nixosModules.default
    inputs.home-manager.nixosModules.home-manager
    inputs.nix-citizen.nixosModules.default
    ../../pkgs/Megatronus/packages.nix
    ../../modules/steam/steam.nix
    ../../modules/utils/lact.nix
    ../../modules/utils/nix-secrets.nix
    ../../modules/steam/nix-citizen.nix
    ../../modules/utils/nautilus.nix
    ../../modules/utils/openrgb/openrgb.nix
  ];

  services.localAI = {
    enable = true;
    user = uname;
    # ProtectHome hides symlink targets outside the mounted preset directory.
    presetsDir = "${config.users.users.${uname}.home}/Documents/local-ai/runtime";
    cudaArchitecture = "120"; # GeForce RTX 5070 Ti
    steamUnload = true;
    tailnetHost = "megatronus.tail408cbd.ts.net";
  };

  # Timezone
  time.timeZone = "America/Vancouver";

  nixpkgs = {
    config.allowUnfree = true;

    overlays = [
      (final: prev: {
        nur = import inputs.nur {
          nurpkgs = prev;
          pkgs = prev;
        };
      })
    ];
  };

  users = {
    groups = {
      i2c = {};
      wireshark = {};
      docker = {};
    };

    users = {
      ${uname} = {
        isNormalUser = true;
        description = uname;
        shell = pkgs.fish;
        extraGroups = [
          "wheel" "networkmanager" "audio" "video" "input"
          "plugdev" "bluetooth" "i2c" "wireshark" "libvirtd" "docker" "openrazer" "kvm" 
        ];
      };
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
    freetype
    fontconfig
    corefonts
  ];
  
  boot = {
    loader = {
      efi = {
        canTouchEfiVariables = true;
        efiSysMountPoint = "/boot"; # must match your filesystem mount
      };

      grub = {
        enable = true;
        efiSupport = true;
        device = "nodev";
        useOSProber = true;
        # efiInstallAsRemovable = true; # uncomment if firmware ignores variables
      };
    };

    kernelPackages = pkgs.linuxPackages_zen;
    kernelModules = [ "i2c-dev" "kvm-amd" ];
    initrd.availableKernelModules = [ "i2c-dev" "kvm-amd"];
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
    printing = { 
      enable = true;
      drivers = [ pkgs.brlaser ];
    };

    avahi = {
      enable = false;
      nssmdns4 = true;
      openFirewall = true;
    };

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
  hostName = "Megatronus";
  firewall.enable = true;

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

  graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      config.boot.kernelPackages.nvidiaPackages.latest
      nvidia-vaapi-driver
    ];
  };

  nvidia = {
    modesetting.enable = true;

    powerManagement.enable = false;
    powerManagement.finegrained = false;

    open = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.latest;
    };
  };

  virtualisation = {
    docker = {
      enable = true;
      enableOnBoot = true;
      rootless = {
        enable = true;
        setSocketVariable = true;
      };
    };

    libvirtd = {
      enable = true;
      qemu = {
        package = pkgs.qemu_kvm;          
        swtpm.enable = true;  
      };
    };
    spiceUSBRedirection.enable = true;
  };

  services.spice-vdagentd.enable = true;
  services.xserver.videoDrivers = [ "nvidia" ];
  services.printing.browsed.enable = true;
  
  i18n = {
    defaultLocale = "en_US.UTF-8";
    extraLocaleSettings = lib.genAttrs [
      "LC_ADDRESS" "LC_IDENTIFICATION" "LC_MEASUREMENT" "LC_MONETARY"
      "LC_NAME" "LC_NUMERIC" "LC_PAPER" "LC_TELEPHONE" "LC_TIME"
    ] (_: "en_US.UTF-8");
  };

  programs = {
    fish.enable = true;
    virt-manager.enable = true;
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
    shellAliases.sudo = "doas";
    systemPackages = with pkgs; [
      bluez tlp lm_sensors openssl nh pciutils libva-utils vdpauinfo mesa vulkan-tools glib-networking openrazer-daemon
 polychromatic android-tools
    ];
    variables = envVars.system;
  };

  services.udev.packages = [
    pkgs.rwedid
    (pkgs.writeTextDir "lib/udev/rules.d/72-razer-viper-v4-pro.rules" ''
      SUBSYSTEM=="hidraw", ATTRS{idVendor}=="1532", ATTRS{idProduct}=="00e5", TAG+="uaccess"
      SUBSYSTEM=="hidraw", ATTRS{idVendor}=="1532", ATTRS{idProduct}=="00e6", TAG+="uaccess"
    '')
  ];
  system.stateVersion = envVars.stateVersion;

}
