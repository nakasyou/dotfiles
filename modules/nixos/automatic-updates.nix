{ pkgs, ... }:

{
  systemd.services.nixos-auto-update = {
    description = "Update flake inputs and apply a successfully built NixOS generation";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    onFailure = [ "nixos-auto-update-notify.service" ];
    path = [ pkgs.nix pkgs.nixos-rebuild pkgs.git pkgs.coreutils ];
    serviceConfig = {
      Type = "oneshot";
      StateDirectory = "nixos-auto-update";
      UMask = "0077";
    };
    script = ''
      set -euo pipefail
      work=/var/lib/nixos-auto-update/checkout
      rm -rf "$work"
      mkdir -p "$work"
      # /etc/nixos is the immutable source of the currently active generation.
      cp -R --no-preserve=mode,ownership /etc/nixos/. "$work/"
      cd "$work"
      nix flake update nixpkgs nixpkgs-desktop-apps
      nix build .#nixosConfigurations.p14s.config.system.build.toplevel --out-link /var/lib/nixos-auto-update/result
      nixos-rebuild switch --flake .#p14s --no-write-lock-file
    '';
  };

  systemd.timers.nixos-auto-update = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 04:00:00";
      RandomizedDelaySec = "30m";
      Persistent = true;
    };
  };

  systemd.services.nixos-auto-update-notify = {
    description = "Notify the desktop when automatic updates fail";
    serviceConfig = {
      Type = "oneshot";
      User = "nakasyou";
    };
    script = ''
      export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(${pkgs.coreutils}/bin/id -u)/bus"
      ${pkgs.libnotify}/bin/notify-send --urgency=critical \
        "NixOS 自動更新に失敗しました" \
        "journalctl -u nixos-auto-update で詳細を確認できます。"
    '';
  };
}
