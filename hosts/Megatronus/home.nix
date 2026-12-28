{  pkgs, inputs, lib, uname, envVars, ... }:

let
  inherit (pkgs.stdenv.hostPlatform) system;
  allPackages = import ../../pkgs/Megatronus/hm_packages.nix { inherit pkgs; };
  importModules = import ../../lib/imports.nix { inherit lib; };
  # Nixpkgs builds the CLI with --skip-web-ui. Use only the matching
  # release's static assets, keeping the Nix-built server and CLI.
  opencodeRelease = pkgs.fetchurl {
    url = "https://github.com/anomalyco/opencode/releases/download/v2.6.7/opencode-linux-x64.tar.gz";
    hash = "sha256-Uoyo8x4SYKwS46GJgidjf+xSVP0ChvC1bb50C4uochc=";
  };
  opencodeWeb = pkgs.runCommand "opencode-web-2.6.7" { } ''
    tar -xOzf ${opencodeRelease} > release
    mkdir "$out"
    ${pkgs.nodejs}/bin/node <<'JS'
    const fs = require("node:fs");
    const { brotliDecompressSync } = require("node:zlib");
    const data = fs.readFileSync("release");
    // OpenCode app-archive.ts stores a length-prefixed JSON file table.
    const start = data.indexOf('{"LICENSE":[0,');
    if (start < 4) throw Error("Missing OpenCode asset archive");
    const body = start + data.readUInt32LE(start - 4);
    const files = JSON.parse(data.subarray(start, body));
    if (!files["index.html"]) throw Error("Missing web entry point");
    for (const [name, [offset, length]] of Object.entries(files)) {
      if (name.startsWith("/") || name.split("/").includes("..")) throw Error(name);
      const dest = process.env.out + "/" + name;
      fs.mkdirSync(require("node:path").dirname(dest), {recursive: true});
      fs.writeFileSync(dest, brotliDecompressSync(data.subarray(body + offset, body + offset + length)));
    }
    JS
  '';
in
{
  home = {
    username = uname;
    homeDirectory = "/home/${uname}";
    stateVersion = envVars.stateVersion;

    pointerCursor.enable = true;

    packages = allPackages ++ [ pkgs.opencode ];

    sessionVariables = envVars.home;
  };

  systemd.user.services.opencode-web = {
    Unit.Description = "OpenCode local web interface";
    Service = {
      ExecStart = "${pkgs.opencode}/bin/opencode serve --service --hostname 127.0.0.1 --port 4096";
      Environment = "OPENCODE_WEB_DIR=${opencodeWeb}";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "default.target" ];
  };

  xdg.configFile."opencode/opencode.json".text =
    let model = "Qwen4-35B-A3B-Uncensored";
    in builtins.toJSON {
      model = "llamacpp/${model}";
      providers.llamacpp = {
        name = "Local llama.cpp";
        package = "@opencode/ai/providers/openai-compatible";
        settings = {
          baseURL = "http://127.0.0.1:5030/v1";
          apiKey = "local";
        };
        models.${model} = {
          name = model;
          capabilities.tools = true;
          limit = {
            context = 32768;
            output = 8192;
          };
        };
      };
    };

  nixpkgs.config.allowUnfree = true;

  imports = [
    inputs.stylix.homeModules.stylix
    #inputs.dms.homeModules.dank-material-shell
    #inputs.dms-plugin-registry.homeModules.default
    inputs.serpantinum.homeManagerModules.default
    inputs.nixvim.homeModules.nixvim
    inputs.nixcord.homeModules.nixcord


    ../../env/stylix/stylix.nix
    ../../modules/utils/zoxide.nix
    ../../modules/utils/fzf.nix
    ../../modules/utils/fish/hypr_fish.nix
    ../../modules/desktop/hypr/hypr_lua.nix
    #../../modules/desktop/dms/dms-shell.nix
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

