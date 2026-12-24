{
  description = "NixOS config flake";

  inputs = {
    nixpkgs = {
      url = "github:nixos/nixpkgs/nixos-unstable";
    }; 

    nixvim = { 
      url = "github:nix-community/nixvim";
    }; 

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nur = {
      url = "github:nix-community/NUR";
    };
    
    hyprland = {
      url = "github:hyprwm/Hyprland";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    
    niri = {
      url = "github:sodiboo/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-gaming = {
      url = "github:fufexan/nix-gaming";
    };

    stylix = {
      url = "github:danth/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    serpantinum = {
      url = "github:ilyamiro/serpantinum";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixcord = {
      url = "github:FlameFlag/nixcord";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    
    nix-citizen = {
      url = "github:LovingMelody/nix-citizen";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    cryptarch = {
      url = "github:gwimbly03/Cryptarch";
      inputs.nixpkgs.follows = "nixpkgs";
    };

};


outputs = { self, nixpkgs, home-manager, nixvim, nur, hyprland, nixcord, niri, stylix, serpantinum, cryptarch, ... }@inputs:
  let
    uname = "gwimbly";
  in
  {
    packages.x86_64-linux.moonfin-desktop =
      nixpkgs.legacyPackages.x86_64-linux.callPackage ./pkgs/moonfin { };

    nixosConfigurations = {
      Cyclonus = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit self inputs uname;
          envVars = import ./env/Cyclonus.nix;
        };
        modules = [
          ./hosts/Cyclonus/configuration.nix
          inputs.stylix.nixosModules.stylix
        ];
      };

      Megatronus = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit self inputs uname;
            envVars = import ./env/Megatronus.nix;
          };
          modules = [
            ./hosts/Megatronus/configuration.nix
            inputs.stylix.nixosModules.stylix
            inputs.home-manager.nixosModules.home-manager
          ];
      };
    };
  };
}

