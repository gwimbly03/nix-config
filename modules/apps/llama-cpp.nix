{ config, pkgs, lib, uname, ... }:

let
  home = config.users.users.${uname}.home;
  models = "${home}/Models";
  presets = "${home}/.config/llama.cpp";
in
{
  environment.systemPackages = [
    (pkgs.writeTextFile {
      name = "qwen";
      destination = "/bin/qwen";
      executable = true;
      text = "#!${pkgs.python3}/bin/python3 -I\n" + builtins.readFile ./qwen.py;
    })
  ];

  services.llama-cpp = {
    enable = true;
    package = pkgs.llama-cpp.override { cudaSupport = true; };
    settings = {
      host = "127.0.0.1";
      port = 5030;
      models-dir = models;
      models-preset = "${presets}/models.ini";
      models-max = 1;
      # Queue requests so concurrent prompts don't exhaust the shared KV cache.
      parallel = 1;
      sleep-idle-seconds = 300;
    };
  };

  systemd.services.llama-cpp = {
    wantedBy = lib.mkForce [ "multi-user.target" ];
    serviceConfig = {
      # Only expose the two model directories from the user's home.
      User = uname;
      DynamicUser = lib.mkForce false;
      RemoveIPC = lib.mkForce false;
      ProtectHome = lib.mkForce "tmpfs";
      BindReadOnlyPaths = [ models presets ];
    };
  };

  systemd.services.llama-steam-unload = {
    description = "Unload local inference models on Steam game launch";
    wantedBy = [ "multi-user.target" ];
    after = [ "llama-cpp.service" ];
    path = [ pkgs.coreutils pkgs.curl pkgs.jq ];
    serviceConfig = {
      User = uname;
      Restart = "always";
      RestartSec = 5;
    };
    script = ''
      api=http://127.0.0.1:5030/models
      # Follow rotations and ignore previous launches at startup.
      tail -n 0 -F "${home}/.steam/steam/logs/gameprocess_log.txt" |
        while IFS= read -r line; do
          [[ "$line" == *"adding PID "*"SteamLaunch AppId="* ]] || continue
          if [[ -d /run/qwen-image ]]; then touch /run/qwen-image/steam || true; fi
          curl -fsS --max-time 5 "$api" |
            jq -c '.data[] | select(.status.value == "loaded" or .status.value == "loading") | {model: .id}' |
            while IFS= read -r payload; do
              curl -fsS --max-time 30 --json "$payload" "$api/unload" ||
                echo "Steam launch detected but model unload failed" >&2
            done
        done
    '';
  };
}
