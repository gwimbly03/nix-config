{ pkgs, uname, ... }:
let
  lanIP = "192.168.10.218";
  lanSubnet = "192.168.10.0/24";
  # Prefer a local /24 or more specific route before Tailscale's table 52.
  # Ignore broader routes (including the default) so Tailscale works away from home.
  lanRule = "priority 5260 to ${lanSubnet} lookup main suppress_prefixlength 23";
  ip = "${pkgs.iproute2}/bin/ip";
  serve = "${pkgs.tailscale}/bin/tailscale serve --bg --https=443";
  serveOpenCode = "${pkgs.tailscale}/bin/tailscale serve --bg --https=8443";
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
  environment.systemPackages = [ pkgs.caddy ];
  networking.firewall.extraCommands = ''
    iptables -A nixos-fw -i wlan0 -s ${lanSubnet} -d ${lanIP} -p tcp --dport 9443 -j nixos-fw-accept
  '';

  systemd.services.prefer-home-lan = {
    description = "Prefer direct routes to the home LAN over Tailscale";
    wantedBy = [ "multi-user.target" ];
    before = [ "caddy.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStartPre = "-${ip} -4 rule del ${lanRule}";
      ExecStart = "${ip} -4 rule add ${lanRule}";
      ExecStop = "-${ip} -4 rule del ${lanRule}";
    };
  };

  services.caddy = {
    enable = true;
    enableReload = false;
    globalConfig = ''
      admin off
      auto_https disable_redirects
      skip_install_trust
    '';
    extraConfig = ''
      (opencode-ui) {
        header {
          X-Frame-Options DENY
          X-Content-Type-Options nosniff
          Referrer-Policy no-referrer
        }
        @backend path /api /api/* /auth/* /openapi.json
        handle @backend {
          reverse_proxy 127.0.0.1:49374
        }
        handle {
          root * ${opencodeWeb}
          try_files {path} /index.html
          file_server
        }
      }
      https://${lanIP}:9443 {
        tls internal
        @outside not remote_ip ${lanSubnet}
        abort @outside
        import opencode-ui
      }
      http://:8081 {
        bind 127.0.0.1
        import opencode-ui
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
      ExecStart = [
        "${serve} http://127.0.0.1:8080"
        "${serveOpenCode} http://127.0.0.1:8081"
      ];
      ExecStop = [
        "${serveOpenCode} http://127.0.0.1:49374"
        "${serve} http://127.0.0.1:5030"
      ];
      Restart = "on-failure";
      RestartSec = 15;
      TimeoutStartSec = 30;
    };
  };
}
