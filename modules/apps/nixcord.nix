{ config, pkgs, ... }:
let
  phoenix = config.programs.nixcord.finalPackage.phoenix;

  # Keep Phoenix's profile unchanged and isolate only the daemon's data.
  keyring = pkgs.writeShellScript "phoenix-keyring" ''
    export XDG_DATA_HOME="''${XDG_DATA_HOME:-$HOME/.local/share}/discord-phoenix-private"
    unset GNOME_KEYRING_CONTROL
    ${pkgs.coreutils}/bin/mkdir -p -m 700 "$XDG_RUNTIME_DIR/discord-phoenix-keyring"
    exec ${pkgs.gnome-keyring}/bin/gnome-keyring-daemon --foreground --components=secrets \
      --control-directory="$XDG_RUNTIME_DIR/discord-phoenix-keyring"
  '';

  service = pkgs.writeTextDir "share/dbus-1/services/org.freedesktop.secrets.service" ''
    [D-BUS Service]
    Name=org.freedesktop.secrets
    Exec=${keyring}
  '';
in
{
  home.packages = [
    (pkgs.symlinkJoin {
      name = "discord-phoenix-private-keyring";
      paths = [ phoenix ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        rm "$out/bin/discord-phoenix"
        makeWrapper ${pkgs.dbus}/bin/dbus-run-session "$out/bin/discord-phoenix" \
          --prefix XDG_DATA_DIRS : "${service}/share:${pkgs.gcr_3}/share" \
          --add-flags "-- ${phoenix}/bin/discord-phoenix"
      '';
    })
  ];

  programs.nixcord = {
    enable = true;

    discord = {
      electron.enable = false;
      phoenix = {
        enable = true;
        clientMod = "sunbird";
        installPackage = false; # Install only the wrapped client.
      };
    };

    vesktop.enable = false;

    config.plugins.sunbird = {
      read-all.enable = true;
      hide-media.enable = true;
      fakenitro.enable = true;
      better-folders = {
        enable = true;
        closeAllFolders = true;
        sidebar = true;
      };
      clear-urls.enable = true;
      copy-user-urls.enable = true;
      no-ads.enable = true;
      voice-indicator.enable = true;
    };
  };
}
