# P14s automatic updates

Flake updates and full system builds run on GitHub Actions
(`.github/workflows/update-flake.yml`) daily at 00:00 UTC:

1. Updates `nixpkgs`, `nixpkgs-desktop-apps`, `home-manager`, `nix-darwin`,
   `moonbit-overlay`, `nix-vite-plus`, and `llm-agents`.
2. Builds `p14s` (Linux) and `mac-mini` (macOS) and publishes signed cache
   objects to `https://cache.nakasyou.how`.
3. Pushes the updated `flake.lock` to `main` only after the builds and cache
   publish succeed.

On `p14s`, NixOS `system.autoUpgrade` (`nixos-upgrade.timer`) runs daily at
04:00–04:30 (or after the next boot if missed) and switches to
`github:nakasyou/dotfiles/main#p14s` using the prebuilt binary cache without
rebooting or modifying the local checkout.

Inspect the schedule and logs:

```sh
systemctl list-timers nixos-upgrade.timer
journalctl -u nixos-upgrade
```

Run immediately:

```sh
sudo systemctl start nixos-upgrade
```

Rollback if an activation fails:

```sh
sudo nixos-rebuild switch --rollback
```

Disable the timer while diagnosing an issue:

```sh
sudo systemctl stop nixos-upgrade.timer
```
