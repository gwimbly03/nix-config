{ config, lib, pkgs, inputs, uname, envVars, ... }:

let
  allPackages = import ../../pkgs/Cyclonus/hm_packages.nix { inherit pkgs; };
  inherit (config.stylix) fonts;
  qtSettings = version: {
    Appearance = {
      color_scheme_path = "${config.xdg.configHome}/qt${version}ct/colors/serpantinum.conf";
      custom_palette = true;
      icon_theme = "candy-icons";
      standard_dialogs = "default";
      style = "Fusion";
    };
    Fonts = {
      fixed = ''"${fonts.monospace.name},${toString fonts.sizes.applications}"'';
      general = ''"${fonts.sansSerif.name},${toString fonts.sizes.applications}"'';
    };
  };
  starshipLayout = lib.importTOML ../../modules/utils/starship/starship.toml;
  starshipCacheKey = builtins.substring 0 16 (
    builtins.hashString "sha256" (builtins.toJSON config.programs.starship.settings)
  );
  themedStarship = (pkgs.writeShellScriptBin "starship" ''
    base=${lib.escapeShellArg config.programs.starship.configPath}
    cache="''${XDG_CACHE_HOME:-$HOME/.cache}/serpantinum/apps"
    palette="$cache/starship.toml"
    merged="$cache/starship-cyclonus-${starshipCacheKey}.toml"

    if [[ "''${STARSHIP_CONFIG:-$base}" == "$base" && -r "$base" && -s "$palette" ]]; then
      if [[ ! -s "$merged" || "$palette" -nt "$merged" ]]; then
        if temporary=$(${pkgs.coreutils}/bin/mktemp "$merged.XXXXXX"); then
          if { printf 'palette = "serpantinum"\n\n' && ${pkgs.coreutils}/bin/cat "$base" && printf '\n' && ${pkgs.coreutils}/bin/cat "$palette"; } > "$temporary"; then
            ${pkgs.coreutils}/bin/mv -f "$temporary" "$merged"
          else
            ${pkgs.coreutils}/bin/rm -f "$temporary"
          fi
        fi
      fi
      if [[ -s "$merged" ]]; then
        export STARSHIP_CONFIG="$merged"
      fi
    fi
    if [[ "$1" == init ]]; then
      export PATH="''${BASH_SOURCE[0]%/*}:$PATH"
    fi
    exec ${lib.getExe pkgs.starship} "$@"
  '').overrideAttrs (_: {
    passthru = pkgs.starship.passthru;
  });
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

  stylix.targets = {
    alacritty.enable = false;
    gtk.enable = false;
    qt.enable = false;
    starship.enable = false;
  };

  gtk = {
    enable = true;
    theme = { name = "adw-gtk3-dark"; package = pkgs.adw-gtk3; };
    font = {
      inherit (fonts.sansSerif) name package;
      size = fonts.sizes.applications;
    };
    gtk3.extraCss = ''@import url("file://${config.xdg.configHome}/gtk-3.0/serpantinum.css");'';
    gtk4 = {
      theme = null;
      extraCss = ''@import url("file://${config.xdg.configHome}/gtk-4.0/serpantinum.css");'';
    };
  };
  home.pointerCursor.gtk.enable = true;

  qt = {
    enable = true;
    platformTheme.name = "qtct";
    qt5ctSettings = qtSettings "5";
    qt6ctSettings = qtSettings "6";
  };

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
    alacritty.settings = {
      font = {
        normal.family = fonts.monospace.name;
        normal.style = "Regular";
        size = fonts.sizes.terminal;
      };
      window.opacity = 0.65;
    };
    starship = {
      package = lib.mkForce themedStarship;
      settings = {
        format = lib.mkForce (lib.replaceStrings [ "#1C3A5E" ] [ "blue" ] starshipLayout.format);
        time.style = lib.mkForce "bg:black";
        time.format = lib.mkForce (
          lib.replaceStrings [ "#1C3A5E" "#8DFBD2" ] [ "blue" "black" ] starshipLayout.time.format
        );
        directory.read_only_style = lib.mkForce "red";
      };
    };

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

