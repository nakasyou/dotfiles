{ ... }:

{
  system.autoUpgrade = {
    enable = true;
    flake = "github:nakasyou/dotfiles/main#p14s";
    flags = [
      "--refresh"
      "--no-write-lock-file"
    ];
    dates = "04:00";
    randomizedDelaySec = "30min";
    persistent = true;
    allowReboot = false;
  };
}
