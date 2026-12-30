# Working on this NixOS flake

## Find the setting

- Start at `flake.nix`. Check the requested host under `nixosConfigurations` and follow its imports. Megatronus and Cyclonus have different module lists.
- Check `hosts/<host>/configuration.nix` for system settings, `hosts/<host>/home.nix` for user settings and `env/<host>.nix` for host variables. Verify that the target actually imports a file before editing it.
- Shared settings live under `modules/`. The `local-ai` input is pinned in `flake.lock`. Its working checkout is `~/Documents/local-ai`. Compare revisions before assuming a local change is active.
- Preserve existing edits. Keep unrelated lock entries unchanged. Check that new files referenced by the flake are visible to Git.

## Check recommendations

- Verify option names, types and defaults against the pinned module source or evaluated options. Distinguish declared, evaluated and currently running settings.
- For audits, state what you checked. A search without matches cannot prove a repository contains no secrets. Distinguish public keys, private keys, credentials and generated service state.
- Keep plaintext credentials out of Nix expressions, the store, logs and chat. Prefer runtime file paths supported by the consuming service. Check ownership, permissions and availability at startup.
- For credential migrations, identify which hosts need each secret, how each host decrypts it, and how recovery works. Prefer per-host identities. Verify a recovery path before replacing working credentials.

## Validate changes

From the flake root, evaluate each affected host. Substitute Cyclonus when appropriate.

```sh
nix eval --no-write-lock-file --raw .#nixosConfigurations.Megatronus.config.system.build.toplevel.drvPath
```

Check the relevant package or service separately when needed. Evaluation alone does not test activation. For advice-only requests, leave the system unchanged. Report any checks you could not run.
