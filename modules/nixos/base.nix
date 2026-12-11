{ pkgs, ... }:

{
  time.timeZone = "Asia/Tokyo";

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };

  i18n.defaultLocale = "ja_JP.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  users.users.nakasyou = {
    isNormalUser = true;
    description = "Shotaro Nakamura";
    extraGroups = [ "networkmanager" "wheel" "video" "render" "kvm" "docker" "dialout" ];
    packages = with pkgs; [ ];
  };

  nixpkgs.config = {
    allowUnfree = true;
    android_sdk.accept_license = true;
    permittedInsecurePackages = [
      "electron-40.10.5"
    ];
  };

  security.pki.certificateFiles = [
    ../../certificates/mitmproxy-ca-cert.pem
  ];

  # Block roots chaining to the compromised eMudhra intermediates.
  # ("emSign ECC Root CA - G3" was removed upstream in nss-cacert 3.131.1.)
  security.pki.caCertificateBlacklist = [
    "Comodo AAA Services root"
  ];

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
    extra-substituters = [
      "https://cache.nakasyou.how"
      "https://cache.numtide.com"
    ];
    extra-trusted-public-keys = [
      "cache.nakasyou.how-1:BumjaqVgJE6uAuaJcoV1oeFKPEyPxZ73XNmxVskqQZM="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };
  nix.nixPath = [
    "nixpkgs=${pkgs.path}"
    "nixos-config=/etc/nixos/nixos/configuration.nix"
  ];

  # Expose this repository at /etc/nixos so legacy nixos-rebuild can resolve <nixos-config>.
  environment.etc."nixos".source = builtins.path {
    path = ../..;
    name = "etc-nixos";
  };

  environment.systemPackages = with pkgs; [
    vim
    wget
    usbutils
    networkmanager
    net-tools
    iproute2
    inetutils
    traceroute
    nmap
    bind
    ethtool
    wirelesstools
    tcpdump
  ];

  system.stateVersion = "25.11";
}
