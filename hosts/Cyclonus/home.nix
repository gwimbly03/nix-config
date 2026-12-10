{ config, pkgs, inputs, uname, envVars, ... }:

let
  allPackages = import ../../pkgs/Cyclonus/hm_packages.nix { inherit pkgs; };
in
{
  home = {
    username = uname;
    homeDirectory = "/home/${uname}";
    stateVersion = envVars.stateVersion;

    packages = allPackages;

    sessionVariables = envVars.home;
  };

  nixpkgs.config.allowUnfree = true;

  imports = [
    inputs.stylix.homeModules.stylix
    inputs.serpantinum.homeManagerModules.default
    inputs.niri.homeModules.niri
    inputs.nixvim.homeModules.nixvim
    inputs.nixcord.homeModules.nixcord

    ../../env/stylix/stylix.nix
    ../../modules/utils/zoxide.nix
    ../../modules/utils/fzf.nix
    ../../modules/utils/fish/fish.nix
    ../../modules/desktop/niri/niri.nix
    ../../modules/desktop/serpantinum/serpantinum.nix
    ../../modules/apps/nixcord.nix
    ../../modules/nixvim/nixvim.nix
    ../../modules/utils/alacritty.nix
    ../../modules/utils/git.nix
    ../../modules/utils/fastfetch/fastfetch.nix
    ../../modules/utils/ghostty.nix
    ../../modules/apps/obs.nix
    ../../modules/apps/brave.nix
    ../../modules/utils/starship/starship.nix
    ../../modules/utils/superfile.nix
    ../../modules/utils/btop.nix
  ];

  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
  };

  services.cliphist = {
    enable = true;
    allowImages = true;
  };

  programs = {
    home-manager.enable = true;

    nixvim = {
      extraPackages = with pkgs; [ wl-clipboard ];
      opts.clipboard = [ "unnamedplus" ];
    }; 

    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
  };
}

