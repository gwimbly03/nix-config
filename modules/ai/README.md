# Local AI on NixOS

## Megatronus access guide

On this PC, open [AI chat](http://localhost:8080/) or [image generation](http://localhost:8080/images/).
On a phone connected to Tailscale, use [remote chat](https://megatronus.tail408cbd.ts.net/) or [remote images](https://megatronus.tail408cbd.ts.net/images/).
For [OpenCode in a browser](https://192.168.10.218:9443/), connect to the home LAN.

### Network addresses

| Network | Address |
| --- | --- |
| Loopback on Megatronus | `127.0.0.1` (localhost) |
| Home Wi-Fi | `192.168.10.218` on `192.168.10.0/24` |
| Tailscale IPv4 | `100.107.5.58` |
| Tailscale IPv6 | `fd7a:115c:a1e0::3137:53a` |
| Tailscale HTTPS hostname | `megatronus.tail408cbd.ts.net` |

Use the hostname for Tailscale HTTPS so the certificate matches. Localhost always refers to the device running the browser or client.

### OpenCode

| Access | Address | Purpose |
| --- | --- | --- |
| Home LAN | <https://192.168.10.218:9443/> | Caddy serves the browser UI and proxies API requests. |
| This PC | <http://127.0.0.1:49374> | Local API base for authenticated clients. |
| Tailscale | <https://megatronus.tail408cbd.ts.net:8443> | Remote API base for authenticated clients. |

The LAN UI uses Caddy's private certificate authority. The test client could not verify the certificate. Verify and trust the correct Caddy root certificate on each client before signing in.

Both API servers returned HTTP 404 at `/` and HTTP 401 at `/openapi.json` without credentials. Port 8443 does not serve the browser UI.

### llama.cpp and image generation

| Service | This PC | Tailscale |
| --- | --- | --- |
| Chat through Caddy | <http://localhost:8080/> | <https://megatronus.tail408cbd.ts.net/> |
| Native llama.cpp UI | <http://localhost:5030/> | Use the chat link above |
| OpenAI-compatible API base | <http://localhost:5030/v1> | <https://megatronus.tail408cbd.ts.net/v1> |
| Available models | <http://localhost:5030/v1/models> | <https://megatronus.tail408cbd.ts.net/v1/models> |
| Health check | <http://localhost:5030/health> | — |
| Image generator | <http://localhost:8080/images/> | <https://megatronus.tail408cbd.ts.net/images/> |
| Image backend | <http://localhost:5031/> | Use the image generator link above |

### Performance dashboard

| Access | Dashboard | JSON counters |
| --- | --- | --- |
| Megatronus | [Local metrics](http://localhost:8080/metrics/) | [Local JSON](http://localhost:8080/metrics/data) |
| Tailscale | [Remote metrics](https://megatronus.tail408cbd.ts.net/metrics/) | [Remote JSON](https://megatronus.tail408cbd.ts.net/metrics/data) |

After applying the NixOS configuration, open either dashboard. The page
updates every five seconds while visible. Pause updates to hold a reading.
Use the Caddy links above even when working in OpenCode. Port 9443 serves
OpenCode separately.

- CPU, RAM, NVIDIA GPU utilization, VRAM, temperature and power cover the entire PC.
- Prompt and generation rates are tokens per second between samples. Active
  and queued requests are aggregate counts for the loaded llama.cpp model,
  including requests from both clients. These are not per-chat statistics.
- A dash means the reading is unavailable. With no model loaded the collector
  skips inference counters. It requests metrics with `autoload=false`.
- The collector keeps only a short-lived sample in memory. Anyone with access
  to this dashboard can see the loaded model name and system activity.
  The endpoint does not return prompts, images or conversation history.

To troubleshoot, run `systemctl status ai-metrics caddy llama-cpp` and
`curl -fsS http://127.0.0.1:8080/metrics/data | jq`.

### Port reference

| Port | Access | Service |
| --- | --- | --- |
| 443 | Tailscale HTTPS | Chat, images, dashboard and inference API through Caddy |
| 5030 | Loopback | llama.cpp inference and native UI |
| 5031 | Loopback | Image generation backend |
| 5032 | Loopback | Reference image importer behind `/images/reference` |
| 5033 | Loopback | Read-only performance collector at `/metrics/data` |
| 8080 | Loopback | Caddy chat, images and performance dashboard |
| 8443 | Tailscale HTTPS | OpenCode API |
| 9443 | Home LAN HTTPS | OpenCode web UI and API proxy |
| 49374 | Loopback | OpenCode API backend |

Addresses and routes checked on 2026-12-29. To recheck after a network or service change, run these commands on Megatronus.

```sh
ip -br -4 addr
tailscale ip
tailscale serve status
ss -ltn
curl -fsS http://127.0.0.1:5030/health
```

## NixOS setup

The separate Git flake lives at `~/Documents/local-ai`. Megatronus imports
`inputs.local-ai.nixosModules.default` and
`inputs.local-ai.homeManagerModules.default`. This folder holds the
editable presets, OpenCode instructions and private access notes.
The LAN proxy, firewall and Tailscale configuration stay in nix-config.

The flake pins [gwimbly03/nix_localai](https://github.com/gwimbly03/nix_localai).
After pushing code from local-ai, advance just this input in nix-config:

```sh
cd ~/.nix-config
nix flake update local-ai
nix eval --raw .#nixosConfigurations.Megatronus.config.system.build.toplevel.drvPath
```

Review the lock change before applying the system configuration.
For uncommitted development, use
`--override-input local-ai "path:$HOME/Documents/local-ai" --no-write-lock-file`
on the evaluation command. Keep secrets outside the source tree.

## Qwen profiles

The router reads a writable `models.ini` from the host. To preview the
Megatronus presets from the repository root, run

```sh
nix-instantiate --eval --strict --json ~/Documents/local-ai/config/qwen-profiles.nix | jq -r .ini
```

On a new machine, merge the desired sections into the host's presets file.
Keep any unrelated models. Refresh the idle router with
`curl -fsS 'http://127.0.0.1:5030/models?reload=1' | jq '.data[].id'`.
The profiles use the same cached Qwen weights and vision projector.
OpenCode reads the profile IDs from the Nix file at build time.

| CLI option | Reasoning | Typical use |
| --- | --- | --- |
| `--profile fast` | Off | Short answers, simple edits |
| `--profile balanced` (default) | 2,048-token thinking budget | Coding and tools |
| `--profile deep` | No separate thinking cap | Harder reasoning within the context and output limits |

Switching profiles replaces the active model when the server allows one model
at a time. Staying on one profile lets the server reuse a matching prompt
prefix. The image worker frees VRAM by unloading the model, which also clears
that cache.

Megatronus uses 4,096 for both batch and microbatch size. On the 5070 Ti
and Ryzen 9 9950X, a synthetic 15,119-token code prompt took 4.36 seconds
to process compared with 12.30 seconds at 2,048 / 512. Generation dropped
from about 69 to 65 tokens per second. These are single-run measurements.
Recheck on new hardware because extra batch memory can move more experts to
the CPU. Keep the 65,536-token context and Q8 cache constant when comparing.

## Megatronus desktop

Home Manager imports ~/Documents/local-ai/modules/home-manager/opencode.nix and generates ~/.config/opencode/opencode.jsonc.
Change the provider and agent limits in opencode.nix and apply the NixOS
configuration. TinyFish receives web search queries.

Edit AGENTS.md and models.ini here without rebuilding. Home Manager links
them into ~/.config/opencode and ~/.config/llama.cpp respectively. The
sandboxed server mounts this folder read-only and reads models.ini directly.
Keep secrets outside this directory. Reload OpenCode after instruction changes
and refresh the idle router after preset changes.


## Shared capabilities and separate histories

OpenCode and llama.cpp use the same Qwen profiles and local media worker.
Each client launches its own MCP adapter. Image and GIF results return to the
caller. The worker uses request-local temporary storage and has no shared
gallery. Each app manages its own conversations. There is no history sync.
Both clients compete for the same GPU. Generating an image can unload the
text model. This setup does not isolate files from programs running as the
same Linux user.

OpenCode uses its built-in TinyFish provider. In llama.cpp chat, enable
the Qwen MCP tools for web_search, generate_image and create_gif. Search
queries leave the PC for TinyFish. Only send public terms. Shell and file
tools remain in OpenCode. The browser animation canvas and upload editor
remain in the llama.cpp web UI.

## OpenCode snapshot sharing

Use `/share` or `/share 1h` to publish a static snapshot immediately on
Tailscale Funnel port 10000. The default lifetime is 24 hours. Anyone
with the URL can read it. Use `/share preview` to choose messages first.

Use `/shares` to see expiration times, `/unshare <id>` for one link, or
`/unshare` for all links in this conversation. Keep the PC online.

### Live links and manual edits

Use `/share live` or `/share live 1h` to publish immediately with automatic updates. Future prompts and final replies then appear without further
approval. Static links remain the default.

Use `/shares` to find an ID, then `/update <id>` in the original conversation.
Review the selected messages. Check **Include future messages automatically**
to keep or enable live updates. Leave it unchecked to freeze the link.
The URL and original expiry stay the same. Older links without saved
selections require you to select messages again.

In preview mode the helper prints both the private review URL and the reserved Tailscale
URL. The latter stays inactive until you publish. Open the private preview
on this PC, optionally name the page and review the selection. After
publishing, run `/shares` in the original chat to recover its public URLs.
