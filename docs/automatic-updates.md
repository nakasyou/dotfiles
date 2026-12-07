# P14s automatic updates

`nixos-auto-update.timer` runs daily at 04:00–04:30, or after the next boot
when a run was missed. It copies the active generation's `/etc/nixos` source
into `/var/lib/nixos-auto-update/checkout`, updates `nixpkgs` and
`nixpkgs-desktop-apps`, builds the complete system, then switches to it.
It never requests a reboot. Other inputs stay pinned.

The working repository is not modified. Each successful generation embeds its
updated lock file, which is the starting point for the next automatic update.
Before manually rebuilding from this repository, bring its lock file forward
with `nix flake update nixpkgs nixpkgs-desktop-apps` to avoid reverting automatic
package updates. Nixpkgs packaging delays still apply.

Inspect the schedule and logs:

```sh
systemctl list-timers nixos-auto-update.timer
journalctl -u nixos-auto-update
```

Run immediately:

```sh
sudo systemctl start nixos-auto-update
```

Failures trigger a desktop notification when the user session is available;
the journal remains available when logged out. A build failure prevents the
switch. An activation failure can require manual inspection or rollback:

```sh
sudo nixos-rebuild switch --rollback
```

Old generations are retained according to the existing 14-day garbage
collection policy. Disable the timer while diagnosing a failed update:

```sh
sudo systemctl stop nixos-auto-update.timer
```
