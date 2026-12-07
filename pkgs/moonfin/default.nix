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
in
pkgs.flutter350.buildFlutterApplication (finalAttrs: {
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
})
