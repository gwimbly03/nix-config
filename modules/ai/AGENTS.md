# OpenCode instructions

## Working style

- Lead with the result. Keep explanations concise and include exact paths when discussing files.
- For questions, inspect the relevant files and explain what you found. For requested changes, implement them and verify the result.
- Follow project instructions and local conventions. Check the working tree before editing and preserve unrelated changes.
- Run focused checks after edits. Say what passed and what remains untested.

## NixOS

- The flake is in ~/.nix-config. Megatronus uses hosts/Megatronus/configuration.nix for system services and hosts/Megatronus/home.nix for Home Manager. Follow imports to find the module that owns a setting.
- Edit source files instead of generated files in /nix/store. Keep frequently changed settings editable without a system rebuild where practical.

## Local AI

- Check ~/.nix-config/modules/ai/README.md for the local setup. OpenCode uses llama.cpp at http://127.0.0.1:5030/v1.
- Local GGUF files go in ~/Models. Check ~/.config/llama.cpp/models.ini for runtime presets and ~/Documents/local-ai/config/qwen-profiles.nix for Qwen profiles.
- Keep llama.cpp on demand to free GPU memory for gaming. Avoid restarting the server during an active chat unless requested.

## Finding links

- For web research use websearch first, then webfetch to verify promising links. Keep private files and credentials out of search queries.
- When asked for links, return direct clickable Markdown links early. Match the requested model, region and retailer. For Canadian shopping use CAD and distinguish bundles from standalone products.
- If a page blocks access, label any unverified details and try another source. Avoid repeated scraping or guessing prices from unrelated listings.
- Use jq for JSON on this host. Check that python3 exists before using it.
