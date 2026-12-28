{ pkgs, uname, ... }:
let
  serve = "${pkgs.tailscale}/bin/tailscale serve --bg --https=443";
in
{
  environment.systemPackages = [ pkgs.caddy ];

  services.caddy = {
    enable = true;
    enableReload = false;
    globalConfig = "admin off";
    extraConfig = ''
      http://:8080 {
        bind 127.0.0.1
        redir /images /images/ 308
        handle_path /images/* {
          reverse_proxy 127.0.0.1:5031
        }
        handle {
          reverse_proxy 127.0.0.1:5030
        }
      }
    '';
  };

  # Tailscale terminates HTTPS. Restore the previous chat route on shutdown.
  systemd.services.ai-tailnet = {
    description = "Route private HTTPS through Caddy";
    wantedBy = [ "multi-user.target" ];
    after = [ "caddy.service" "tailscaled.service" ];
    requires = [ "caddy.service" "tailscaled.service" ];
    partOf = [ "caddy.service" "tailscaled.service" ];
    serviceConfig = {
      Type = "oneshot";
      User = uname;
      RemainAfterExit = true;
      ExecStart = "${serve} http://127.0.0.1:8080";
      ExecStop = "${serve} http://127.0.0.1:5030";
      Restart = "on-failure";
      RestartSec = 15;
      TimeoutStartSec = 30;
    };
  };
}
