{ serpantinum, uname, ... }:

{
  programs.serpantinum = {
    enable = true;
    systemd.enable = true;

    settings = {
      wallpaperDir = "/home/${uname}/.nix-config/assets/wallpapers/";

      general = {
        language = "en";
        weatherUnit = "metric";
        weatherInterval = 30;
      };

      bar = {
        position = "top";
        style = "solid";
        width = 40;
        workspaceCount = 10;
        modules = {
          left = [ "workspaces" ];
          center = [ "time" ];
          right = [ "tray" [ "kb" "wifi" "bt" "vol" "bat" ] ];
        };
      };

      theme = {
        fontFamily = "Good Times";
        borderRadius = 12;
        matugen = true;
        # Home Manager supplies the Fastfetch preset.
        apps = [
          "alacritty"
          "bat"
          "cava"
          "fish"
          "fzf"
          "gtk"
          "kitty"
          "lsd"
          "neovim"
          "qt"
          "starship"
          "superfile"
        ];
      };

      notifications = {
        dnd = false;
        position = "top right";
        sound = true;
      };
    };
  };
}



