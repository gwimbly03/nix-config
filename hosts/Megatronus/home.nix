{  pkgs, osConfig, inputs, uname, envVars, ... }:

let
  inherit (pkgs.stdenv.hostPlatform) system;
  allPackages = import ../../pkgs/Megatronus/hm_packages.nix { inherit pkgs; };
in
{
  home = {
    username = uname;
    homeDirectory = "/home/${uname}";
    stateVersion = envVars.stateVersion;

    pointerCursor.enable = true;

    packages = allPackages;

    sessionVariables = envVars.home;
  };

  programs.localAI = {
    sharing.enable = true;
    enable = true;
    configDir = osConfig.services.localAI.presetsDir;
  };

  nixpkgs.config.allowUnfree = true;

  imports = [
    inputs.local-ai.homeManagerModules.default
    inputs.stylix.homeModules.stylix
    inputs.serpantinum.homeManagerModules.default
    inputs.nixvim.homeModules.nixvim
    inputs.nixcord.homeModules.nixcord


    ../../env/stylix/stylix.nix
    ../../modules/utils/zoxide.nix
    ../../modules/utils/fzf.nix
    ../../modules/utils/fish/hypr_fish.nix
    ../../modules/desktop/hypr/hypr_lua.nix
    ../../modules/desktop/serpantinum/serpantinum.nix
    ../../modules/apps/nixcord.nix
    ../../modules/nixvim/nixvim.nix
    ../../modules/utils/alacritty.nix
    ../../modules/utils/kitty.nix
    ../../modules/utils/git.nix
    ../../modules/utils/fastfetch/fastfetch.nix
    ../../modules/apps/obs.nix
    ../../modules/utils/superfile.nix
    ../../modules/utils/starship/starship.nix
    ../../modules/utils/lsd.nix

  ];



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

