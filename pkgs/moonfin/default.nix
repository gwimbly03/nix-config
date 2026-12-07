{ pkgs }:

let
  inherit (pkgs) lib;
  inherit (pkgs.libretro) fceumm ppsspp;
  coreManifest = pkgs.runCommand "moonfin-libretro-manifest" { } ''
    mkdir -p "$out/system/PPSSPP"
    cp -R ${ppsspp.src}/assets/. "$out/system/PPSSPP/"
    test -f "$out/system/PPSSPP/compat.ini"

    cat > "$out/cores.json" <<JSON
    {
      "cores": {
        "fceumm": {
          "path": "${fceumm}/lib/retroarch/cores/fceumm_libretro.so"
        },
        "ppsspp": {
          "path": "${ppsspp}/lib/retroarch/cores/ppsspp_libretro.so",
          "systemDirectory": "$out/system"
        }
      }
    }
    JSON
  '';
  moonfin = pkgs.flutter350.buildFlutterApplication (finalAttrs: {
    pname = "moonfin-desktop";
    version = "2.7.0";

    src = pkgs.fetchFromGitHub {
      owner = "Moonfin-Client";
      repo = "Moonfin-Core";
      tag = finalAttrs.version;
      hash = "sha256-fbc3ZKe/6/3Wik+GzEvpkYGxkOEdHIC84O4BcU7Ho+A=";
    };

    pubspecLock = lib.importJSON ./pubspec.lock.json;

    gitHashes = {
      background_downloader = "sha256-4EGBC6cyOAmK9BLs4B9iYmeYuzmoIAQHuepr4PzRguE=";
      media_kit_video = "sha256-Co7GhsCEcyCFTdaMerAl+EqKt/xzZ5mtj5J1SXBOCZ8=";
      media_kit_libs_windows_video = "sha256-Co7GhsCEcyCFTdaMerAl+EqKt/xzZ5mtj5J1SXBOCZ8=";
    };

    patches = [ ./libretro-cores.patch ];

    nativeBuildInputs = with pkgs; [
      autoPatchelfHook
      copyDesktopItems
    ];

    buildInputs = with pkgs; [
      alsa-lib
      gtk3
      libarchive
      libepoxy
      libsecret
      libsoup_3
      librsvg
      mpv
      sqlite
      webkitgtk_4_1
    ];

    extraWrapProgramArgs = [
      "--prefix" "LD_LIBRARY_PATH" ":" (lib.makeLibraryPath [ pkgs.mpv pkgs.sqlite pkgs.systemd ])
      "--set" "MOONFIN_LIBRETRO_MANIFEST" "${coreManifest}/cores.json"
    ];

    desktopItems = [
      (pkgs.makeDesktopItem {
        name = "org.moonfin.linux";
        desktopName = "Moonfin";
        comment = "Jellyfin & Emby media client";
        exec = "moonfin %U";
        icon = "org.moonfin.linux";
        startupWMClass = "org.moonfin.linux";
        categories = [ "AudioVideo" "Video" ];
        mimeTypes = [ "x-scheme-handler/moonfin" ];
      })
    ];

    postInstall = ''
      install -Dm644 assets/icons/app_icon.png \
        "$out/share/icons/hicolor/512x512/apps/org.moonfin.linux.png"
    '';

    meta.mainProgram = "moonfin";
  });

  keyringDaemon = pkgs.writeShellScript "moonfin-keyring-daemon" ''
    export XDG_DATA_HOME="''${XDG_DATA_HOME:-$HOME/.local/share}/moonfin-private-keyring"
    unset GNOME_KEYRING_CONTROL
    exec ${pkgs.gnome-keyring}/bin/gnome-keyring-daemon --foreground --components=secrets
  '';

  keyringService = pkgs.writeTextDir "share/dbus-1/services/org.freedesktop.secrets.service" ''
    [D-BUS Service]
    Name=org.freedesktop.secrets
    Exec=${keyringDaemon}
  '';

  launchMoonfin = pkgs.writeShellScript "launch-moonfin" ''
    default_collection=$(${pkgs.glib}/bin/gdbus call --session \
      --dest org.freedesktop.secrets --object-path /org/freedesktop/secrets \
      --method org.freedesktop.Secret.Service.ReadAlias default) || exit 1

    # Moonfin's storage plugin requires a default collection before its first read.
    if [[ "$default_collection" == "(objectpath '/',)" ]]; then
      if ! printf '%s' moonfin | ${pkgs.libsecret}/bin/secret-tool store \
        --label="Moonfin keyring setup" application moonfin purpose keyring-setup; then
        exit 1
      fi
      ${pkgs.libsecret}/bin/secret-tool clear application moonfin purpose keyring-setup || exit 1
    fi

    exec ${moonfin}/bin/moonfin "$@"
  '';
in
pkgs.symlinkJoin {
  inherit (moonfin) name pname version meta;
  paths = [ moonfin ];
  nativeBuildInputs = [ pkgs.makeWrapper ];

  postBuild = ''
    rm "$out/bin/moonfin"
    makeWrapper ${pkgs.dbus}/bin/dbus-run-session "$out/bin/moonfin" \
      --prefix XDG_DATA_DIRS : "${keyringService}/share:${pkgs.gcr_3}/share" \
      --add-flags "-- ${launchMoonfin}"
  '';
}
