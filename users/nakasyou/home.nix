{ config, inputs, lib, osConfig, pkgs, ... }:

let
  llmAgentsPackages = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  opencode = pkgs.symlinkJoin {
    name = "opencode-${llmAgentsPackages.opencode2.version}";
    paths = [ llmAgentsPackages.opencode2 ];
    postBuild = ''
      ln -s opencode2 "$out/bin/opencode"
    '';
  };
  devinCli = inputs.devin-cli.packages.${pkgs.stdenv.hostPlatform.system}.devin;
  unstablePkgs = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  desktopAppPkgs = import inputs.nixpkgs-desktop-apps {
    system = pkgs.stdenv.hostPlatform.system;
    config.allowUnfree = true;
  };
  vesktopLatest = desktopAppPkgs.vesktop.overrideAttrs (finalAttrs: previousAttrs: {
    version = "1.7.2";
    buildInputs = previousAttrs.buildInputs ++ (with desktopAppPkgs; [
      libx11
      libxrandr
      libxtst
      libxt
    ]);
    src = desktopAppPkgs.fetchFromGitHub {
      owner = "Vencord";
      repo = "Vesktop";
      rev = "v${finalAttrs.version}";
      hash = "sha256-BvUcoCNUj+O5Qs3V2V4hvZJI6RwcxfmwmPFNYNQXX4U=";
    };
    pnpmDeps = previousAttrs.pnpmDeps.overrideAttrs {
      inherit (finalAttrs) version src;
      outputHash = "sha256-sPc/crZsQM2CNmCiwnxWKLDNMk/Vnsaao97NrUnwdow=";
    };
  });
  vscodeLatest = (import inputs.nixpkgs-unstable {
    system = pkgs.stdenv.hostPlatform.system;
    config.allowUnfreePredicate = pkg: lib.getName pkg == "vscode";
  }).vscode;
  nodeWithSystemCAs = pkgs.symlinkJoin {
    name = "nodejs-${pkgs.nodejs_26.version}-system-ca";
    paths = [ pkgs.nodejs_26 ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/node" \
        --set SSL_CERT_FILE ${osConfig.security.pki.caBundle} \
        --add-flags --use-openssl-ca
    '';
  };
  bunWithSystemCAs = pkgs.symlinkJoin {
    name = "bun-${unstablePkgs.bun.version}-system-ca";
    paths = [ unstablePkgs.bun ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/bun" \
        --set SSL_CERT_FILE ${osConfig.security.pki.caBundle}
      ln -sfn bun "$out/bin/bunx"
    '';
  };
  # The channel still carries uv before the eMudhra trust-store fix.
  uvPatched = pkgs.stdenv.mkDerivation {
    pname = "uv";
    version = "0.13.4";
    src = pkgs.fetchurl {
      url = "https://github.com/astral-sh/uv/releases/download/0.13.4/uv-x86_64-unknown-linux-gnu.tar.gz";
      hash = "sha256-K0KDlvElctRCnPIQyiNN1ZmjOzrwlYpNXtVp1j4/NE8=";
    };
    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    buildInputs = [ pkgs.stdenv.cc.cc.lib ];
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      install -Dm755 uv "$out/bin/uv"
      install -Dm755 uvx "$out/bin/uvx"
      runHook postInstall
    '';
    meta.platforms = [ "x86_64-linux" ];
  };
  cloudflaredLatest = pkgs.stdenvNoCC.mkDerivation {
    pname = "cloudflared";
    version = "2026.12.0";
    src = pkgs.fetchurl {
      url = "https://github.com/cloudflare/cloudflared/releases/download/2026.12.0/cloudflared-linux-amd64";
      hash = "sha256-Vac/QN+sm+5KO96D2Oj/k2S6NYFsSSGtypSdxPubo+8=";
    };
    dontUnpack = true;
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      install -Dm755 "$src" "$out/bin/cloudflared"
      runHook postInstall
    '';
    meta.platforms = [ "x86_64-linux" ];
  };
  agentBrowser = pkgs.callPackage ../../pkgs/agent-browser.nix { };
  panerelay = pkgs.callPackage ../../pkgs/panerelay.nix { };
  panerelayNativeHostManifest = ''
    {
      "name": "org.panerelay.bridge",
      "description": "Panerelay local browser and agent bridge",
      "path": "${panerelay}/bin/panerelay-native-host",
      "type": "stdio",
      "allowed_origins": [
        "chrome-extension://panplnkjlkoceaonlmpdekjphgmbggmi/"
      ]
    }
  '';
  protonVpnPkgs = inputs.nixpkgs-proton-vpn.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  protonVpn = protonVpnPkgs.proton-vpn.overrideAttrs (finalAttrs: {
    version = "4.19.1";
    src = protonVpnPkgs.fetchFromGitHub {
      owner = "ProtonVPN";
      repo = "proton-vpn-gtk-app";
      tag = "v${finalAttrs.version}";
      hash = "sha256-9ROVI69ykbmc/o4X8T1wC0H9ij/6Vi+MN1/0leAbljU=";
    };
  });
  androidSdkRoot = "${androidSdk}/libexec/android-sdk";
  javaHome = "${pkgs.jdk17_headless}/lib/openjdk";
  flameshotGui = pkgs.writeShellScriptBin "flameshot-gui" ''
    exec env QT_QPA_PLATFORM=wayland ${pkgs.flameshot}/bin/flameshot gui "$@"
  '';
  androidComposition = pkgs.androidenv.composeAndroidPackages {
    abiVersions = [ "x86_64" ];
    buildToolsVersions = [ "35.0.0" ];
    includeCmake = false;
    includeEmulator = false;
    includeNDK = false;
    includeSystemImages = false;
    platformVersions = [ "35" ];

    extraLicenses = [
      "android-sdk-preview-license"
      "android-sdk-arm-dbt-license"
      "google-gdk-license"
      "intel-android-extra-license"
      "intel-android-sysimage-license"
    ];
  };
  androidSdk = androidComposition.androidsdk;
  androidStudio = desktopAppPkgs.android-studio.withSdk androidSdk;
  gtk4PkgConfigPackages = with pkgs; [
    cairo
    gdk-pixbuf
    glib
    graphene
    harfbuzz
    gtk4
    pango
    vulkan-loader
  ];
  bambu-studio-appimage = let
    pname = "bambu-studio";
    version = "02.08.02.61";
    src = pkgs.fetchurl {
      url = "https://github.com/bambulab/BambuStudio/releases/download/v${version}/BambuStudio_ubuntu24.04-v${version}-20260820225108.AppImage";
      hash = "sha256-1QGxA/rFQkUT7A6Na8FF+zBxneLH2U1zINcjdAyBp/0=";
    };
    appimageContents = pkgs.appimageTools.extractType2 { inherit pname version src; };
  in pkgs.appimageTools.wrapType2 {
    inherit pname version src;
    extraPkgs = appimagePkgs: [ appimagePkgs.webkitgtk_4_1 ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    extraInstallCommands = ''
      install -m 444 -D \
        ${appimageContents}/BambuStudio.desktop \
        $out/share/applications/BambuStudio.desktop
      install -m 444 -D \
        ${appimageContents}/BambuStudio.png \
        $out/share/icons/hicolor/192x192/apps/BambuStudio.png

      substituteInPlace $out/share/applications/BambuStudio.desktop \
        --replace-fail 'Exec=AppRun' 'Exec=bambu-studio'

      wrapProgram $out/bin/bambu-studio \
        --run 'export XDG_CONFIG_HOME="''${BAMBU_STUDIO_CONFIG_HOME:-$HOME/.config/bambu-studio-appimage}"'
    '';
    meta = {
      description = "Bambu Studio 3D printing slicer (official AppImage)";
      homepage = "https://github.com/bambulab/BambuStudio";
      license = lib.licenses.agpl3Only;
      mainProgram = "bambu-studio";
      platforms = [ "x86_64-linux" ];
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    };
  };
  # Upstream stable lags behind the current nightly release.
  yt-dlp-nightly = pkgs.stdenvNoCC.mkDerivation rec {
    pname = "yt-dlp";
    version = "nightly-2026.08.20.234504";

    src = pkgs.fetchurl {
      url = "https://github.com/yt-dlp/yt-dlp-nightly-builds/releases/download/2026.08.20.234504/yt-dlp_linux";
      hash = "sha256-YSy26oB6YRaLDQIKpuHoexjRKasGaIeuQSjtj6BBBxc=";
    };

    dontUnpack = true;

    installPhase = ''
      runHook preInstall

      install -Dm755 $src $out/bin/yt-dlp

      runHook postInstall
    '';

    meta = with lib; {
      description = "Feature-rich command-line audio/video downloader";
      homepage = "https://github.com/yt-dlp/yt-dlp";
      downloadPage = "https://github.com/yt-dlp/yt-dlp-nightly-builds/releases";
      license = licenses.unlicense;
      mainProgram = "yt-dlp";
      platforms = platforms.linux;
      sourceProvenance = with sourceTypes; [ binaryNativeCode ];
    };
  };
  codexStandalonePath = "${config.home.homeDirectory}/.codex/packages/standalone/current/codex";
  codexStandalone = pkgs.writeShellScriptBin "codex" ''
    exec "${codexStandalonePath}" "$@"
  '';
  codexInstallerPath = lib.makeBinPath (with pkgs; [
    coreutils
    curl
    findutils
    gawk
    gnugrep
    gnused
    gnutar
    gzip
    util-linux
  ]);
  vastai = pkgs.python3Packages.buildPythonApplication rec {
    pname = "vastai";
    version = "1.0.8";
    pyproject = true;

    src = pkgs.fetchPypi {
      inherit pname version;
      sha256 = "sha256-CIj6hS0x3OPBXynE8EGr2WqfbDEjx4JEf3wQNCO1blY=";
    };

    build-system = with pkgs.python3Packages; [
      poetry-core
      poetry-dynamic-versioning
    ];

    pythonRelaxDeps = [
      "aiodns"
      "borb"
      "cryptography"
      "psutil"
      "pycares"
    ];

    dependencies = with pkgs.python3Packages; [
      xdg
      (borb.overridePythonAttrs (_: {
        doCheck = false;
      }))
      requests
      python-dateutil
      urllib3
      pyparsing
      aiohttp
      aiodns
      pycares
      anyio
      psutil
      pycryptodome
      argcomplete
      curlify
      rich
      cryptography
    ];

    pythonImportsCheck = [
      "vastai"
      "vastai_sdk"
    ];

    meta = with lib; {
      description = "CLI and SDK for Vast.ai GPU Cloud Service";
      homepage = "https://vast.ai";
      changelog = "https://github.com/vast-ai/vast-cli/releases";
      license = licenses.mit;
      mainProgram = "vastai";
    };
  };
in
{
  imports = [ inputs.codex-desktop-linux.homeManagerModules.default ];

  home.username = "nakasyou";
  home.homeDirectory = "/home/nakasyou";
  home.stateVersion = "25.11";
  home.sessionVariables = {
    ANDROID_HOME = androidSdkRoot;
    ANDROID_SDK_ROOT = androidSdkRoot;
    DOTFILES_DIR = "${config.home.homeDirectory}/dotfiles";
    JAVA_HOME = javaHome;
    NIXOS_OZONE_WL = "1";
    PKG_CONFIG_PATH = lib.makeSearchPathOutput "dev" "lib/pkgconfig" gtk4PkgConfigPackages;
    CODEX_CLI_PATH = codexStandalonePath;
  };
  home.sessionPath = [
    "${config.home.homeDirectory}/.bun/bin"
    "${config.home.homeDirectory}/.local/bin"
    "${javaHome}/bin"
    "${androidSdkRoot}/emulator"
    "${androidSdkRoot}/platform-tools"
  ];

  programs.home-manager.enable = true;
  programs.zoxide.enable = true;
  programs.codexDesktopLinux = {
    enable = true;
    linuxFeatures = [
      "agent-workspace"
      "appshots"
      "browser-proxy"
      "codex-micro"
      "computer-use-linux"
      "node-repl-reaper"
      "record-and-replay"
      "remote-control-ui"
      "remote-mobile-control"
      "shallow-repository-watches"
      "thorium-chrome-plugin"
    ];
  };
  services.flameshot = {
    enable = true;
  };

  xdg.configFile."codex-desktop/electron-flags.conf" = {
    text = ''
      --ozone-platform-hint=auto
      --enable-wayland-ime
    '';
    force = true;
  };
  xdg.configFile."brave-flags.conf" = {
    text = ''
      --ozone-platform=wayland
      --enable-features=WaylandWindowDecorations
      --enable-wayland-ime
    '';
    force = true;
  };
  xdg.configFile."code-flags.conf" = {
    text = ''
      --ozone-platform=wayland
      --enable-features=WaylandWindowDecorations
      --enable-wayland-ime
    '';
    force = true;
  };
  xdg.configFile."shojiwm" = {
    source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/config/shojiwm";
    force = true;
  };
  xdg.configFile."shoji-bar-2" = {
    source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/config/shoji-bar-2";
    force = true;
  };
  xdg.configFile."mimeapps.list".force = true;
  xdg.configFile."monitors.xml" = {
    source = ../../gnome/monitors.xml;
    force = true;
  };
  xdg.configFile."Kvantum/Katerial_Light_RedPink".source = ../../config/dolphin-material/Katerial_Light_RedPink;
  xdg.configFile."Kvantum/kvantum.kvconfig".source = ../../config/dolphin-material/kvantum.kvconfig;
  xdg.configFile."qt6ct/qt6ct.conf".source = ../../config/dolphin-material/qt6ct.conf;
  xdg.configFile."google-chrome/NativeMessagingHosts/org.panerelay.bridge.json".text = panerelayNativeHostManifest;
  xdg.configFile."chromium/NativeMessagingHosts/org.panerelay.bridge.json".text = panerelayNativeHostManifest;
  xdg.configFile."BraveSoftware/Brave-Browser/NativeMessagingHosts/org.panerelay.bridge.json".text = panerelayNativeHostManifest;
  xdg.dataFile."color-schemes/Katerial_Light_RedPink.colors".source = ../../config/dolphin-material/Katerial_Light_RedPink.colors;
  xdg.dataFile."applications/mimeapps.list".force = true;
  xdg.dataFile."dbus-1/services/org.freedesktop.FileManager1.service".source =
    "${pkgs.nautilus}/share/dbus-1/services/org.freedesktop.FileManager1.service";
  home.file.".profile".text = ''
    for hm_session_vars in \
      "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh" \
      "/etc/profiles/per-user/$USER/etc/profile.d/hm-session-vars.sh"
    do
      if [ -f "$hm_session_vars" ]; then
        . "$hm_session_vars"
        break
      fi
    done

    if [ -n "$BASH_VERSION" ] && [ -f "$HOME/.bashrc" ]; then
      . "$HOME/.bashrc"
    fi
  '';
  home.file.".bashrc" = {
    force = true;
    text = ''
      if [ -d "$HOME/.nix-profile/bin" ]; then
        export PATH="$HOME/.nix-profile/bin:$PATH"
      fi

      if [ -d "$HOME/.local/bin" ]; then
        export PATH="$HOME/.local/bin:$PATH"
      fi

      for hm_session_vars in \
        "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh" \
        "/etc/profiles/per-user/$USER/etc/profile.d/hm-session-vars.sh"
      do
        if [ -f "$hm_session_vars" ]; then
          . "$hm_session_vars"
          break
        fi
      done

      export PATH="$HOME/.npm-global/bin:$PATH"

      if [[ $- == *i* ]]; then
        eval "$(${pkgs.zoxide}/bin/zoxide init bash)"
      fi

      alias nakasyou-nix-rebuild="sudo nixos-rebuild switch --flake path:/home/nakasyou/dotfiles#p14s"
      alias nix-update='sudo nixos-rebuild switch --flake ~/dotfiles#p14s'
      alias rpi-imager='sudo env QT_QPA_PLATFORM=wayland XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" WAYLAND_DISPLAY="$WAYLAND_DISPLAY" ${pkgs.rpi-imager}/bin/rpi-imager'
    '';
  };

  home.activation.configureDolphin = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 \
      --file dolphinrc --group General --key BrowseThroughArchives --type bool true
  '';

  home.activation.installCodexStandalone = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    codex_standalone="${codexStandalonePath}"

    if [ ! -x "$codex_standalone" ]; then
      echo "Installing Codex standalone"
      tmp_dir="$(${pkgs.coreutils}/bin/mktemp -d)"

      cleanup_codex_installer() {
        ${pkgs.coreutils}/bin/rm -rf "$tmp_dir"
      }
      trap cleanup_codex_installer EXIT INT TERM

      ${pkgs.curl}/bin/curl -fsSL https://chatgpt.com/codex/install.sh -o "$tmp_dir/install.sh"
      install_bin_dir="$tmp_dir/bin"
      env \
        PATH="$install_bin_dir:${codexInstallerPath}:$PATH" \
        CODEX_NON_INTERACTIVE=1 \
        CODEX_INSTALL_DIR="$install_bin_dir" \
        CODEX_HOME="${config.home.homeDirectory}/.codex" \
        ${pkgs.bash}/bin/bash "$tmp_dir/install.sh"
    fi
  '';
  home.activation.installGoogleColabCli = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    colab_bin="${config.home.homeDirectory}/.local/bin/colab"

    if [ ! -x "$colab_bin" ]; then
      echo "Installing Google Colab CLI"
      env \
        UV_TOOL_BIN_DIR="${config.home.homeDirectory}/.local/bin" \
        ${pkgs.uv}/bin/uv tool install google-colab-cli
    fi
  '';
  home.packages = with pkgs; [
    (pkgs.callPackage ../../pkgs/cua.nix { })
    (pkgs.callPackage ../../pkgs/agent-desktop.nix { })
    desktopAppPkgs.t3code
    agentBrowser
    panerelay
    (pkgs.callPackage ../../pkgs/grok-bot.nix { })
    androidStudio
    androidSdk
    android-tools
    gcc
    gnumake
    jdk17_headless
    pkg-config
    gtk4
    xorg-server
    xauth
    desktopAppPkgs.google-chrome
    desktopAppPkgs.vscode
    desktopAppPkgs.antigravity-cli
    desktopAppPkgs.antigravity-hub
    desktopAppPkgs.libreoffice
    (pkgs.callPackage ../../pkgs/dolphin-material.nix { })
    (pkgs.callPackage ../../pkgs/sunbird.nix { })
    desktopAppPkgs.rpi-imager
    desktopAppPkgs.blender
    kicad
    bambu-studio-appimage
    desktopAppPkgs.gimp
    gpick
    imagemagick
    inkscape
    desktopAppPkgs.obsidian
    desktopAppPkgs.lmstudio
    git
    gh
    jq
    p7zip
    gnupg
    google-cloud-sdk
    google-cloud-sql-proxy
    cloudflaredLatest
    duckdb
    rclone
    ffmpeg
    desktopAppPkgs.audacity
    pulseaudio
    easyeffects
    kooha
    gnome-sound-recorder
    desktopAppPkgs.vicinae
    nodeWithSystemCAs
    llmAgentsPackages.pi
    vite-plus
    bunWithSystemCAs
    deno
    moonbit-bin.latest
    rustc
    cargo
    rust-analyzer
    clippy
    rustfmt
    lean4
    typst
    yt-dlp-nightly
    uvPatched
    desktopAppPkgs.signal-desktop
    packet
    prismlauncher
    tetrio-desktop
    ghostty
    (ags.override {
      extraPackages = [
        astal.notifd
        astal.tray
        pkgs.gtk4
      ];
    })
    fuzzel
    wofi
    macchanger
    pavucontrol
    v4l-utils
    ripgrep
    grim
    slurp
    (writeShellApplication {
      name = "shoji-screenshot";
      runtimeInputs = [ grim libnotify slurp wl-clipboard xdg-user-dirs ];
      text = ''
        case "''${1:-region}" in
          region) ;;
          *)
            echo "usage: shoji-screenshot [region]" >&2
            exit 2
            ;;
        esac

        geometry="$(slurp)" || exit 0
        screenshot_dir="$(xdg-user-dir PICTURES)/Screenshots"
        mkdir -p "$screenshot_dir"
        screenshot_path="$screenshot_dir/$(date +'%Y-%m-%d_%H-%M-%S').png"

        grim -g "$geometry" "$screenshot_path"
        wl-copy --type image/png < "$screenshot_path"
        notify-send \
          --icon="$screenshot_path" \
          "Screenshot saved" \
          "$screenshot_path"
      '';
    })
    swaybg
    waybar
    wlogout
    networkmanagerapplet
    celluloid
    mpvpaper
    protonVpn
    zip
    (if lib.versionAtLeast desktopAppPkgs.brave.version "1.101.63" then desktopAppPkgs.brave else desktopAppPkgs.brave.overrideAttrs {
      version = "1.101.63";
      src = desktopAppPkgs.fetchurl {
        url = "https://github.com/brave/brave-browser/releases/download/v1.101.63/brave-browser_1.101.63_amd64.deb";
        hash = "sha256-jbM7GhDiKXbR9f1fEN5DybnI3EWi3n/NJx4g5t5lA5Y=";
      };
    })
    gpaste
    gnomeExtensions.appindicator
    gnomeExtensions.dash-to-dock
    gnomeExtensions.blur-my-shell
    gnomeExtensions."hidden-input-method-panel"
    vesktopLatest
    gnome-tweaks
    vastai
    codexStandalone
    opencode
    (llm-agents.grok.overrideAttrs (_: {
      # grok's version check invokes bubblewrap, which GitHub-hosted Linux
      # runners cannot use because unprivileged UID maps are disabled.
      doInstallCheck = false;
    }))
    devinCli
    flameshotGui
    tmux
    screen
    apktool
    apksigner
    jadx
    unzip
    zip
    dex2jar
    radare2
    ghidra
    frida-tools
    mitmproxy
    apkid
    (python3.withPackages (ps: with ps; [
      frida-python
      lief
      r2pipe
    ]))
  ];

  dconf.settings = {
    "io/github/nozwock/Packet" = {
      enable-static-port = true;
      static-port-number = 9300;
    };
    "org/gnome/settings-daemon/plugins/media-keys" = {
      custom-keybindings = [
        "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/vicinae/"
      ];
    };
    "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/vicinae" = {
      name = "Open Vicinae";
      binding = "<Super>a";
      command = "${lib.getExe desktopAppPkgs.vicinae} open";
    };
  };

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "inode/directory" = "org.gnome.Nautilus.desktop";
      "application/x-blender" = "blender.desktop";
      "text/html" = "brave-browser.desktop";
      "x-scheme-handler/http" = "brave-browser.desktop";
      "x-scheme-handler/https" = "brave-browser.desktop";
      "application/msword" = [ "writer.desktop" ];
      "application/vnd.ms-word" = [ "writer.desktop" ];
      "application/vnd.ms-word.document.macroEnabled.12" = [ "writer.desktop" ];
      "application/vnd.ms-word.template.macroEnabled.12" = [ "writer.desktop" ];
      "application/vnd.oasis.opendocument.text" = [ "writer.desktop" ];
      "application/vnd.oasis.opendocument.text-template" = [ "writer.desktop" ];
      "application/vnd.openxmlformats-officedocument.wordprocessingml.document" = [ "writer.desktop" ];
      "application/vnd.openxmlformats-officedocument.wordprocessingml.template" = [ "writer.desktop" ];

      "application/vnd.ms-excel" = [ "calc.desktop" ];
      "application/vnd.ms-excel.sheet.macroEnabled.12" = [ "calc.desktop" ];
      "application/vnd.ms-excel.template.macroEnabled.12" = [ "calc.desktop" ];
      "application/vnd.oasis.opendocument.spreadsheet" = [ "calc.desktop" ];
      "application/vnd.oasis.opendocument.spreadsheet-template" = [ "calc.desktop" ];
      "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" = [ "calc.desktop" ];
      "application/vnd.openxmlformats-officedocument.spreadsheetml.template" = [ "calc.desktop" ];

      "application/vnd.ms-powerpoint" = [ "impress.desktop" ];
      "application/vnd.ms-powerpoint.presentation.macroEnabled.12" = [ "impress.desktop" ];
      "application/vnd.ms-powerpoint.template.macroEnabled.12" = [ "impress.desktop" ];
      "application/vnd.oasis.opendocument.presentation" = [ "impress.desktop" ];
      "application/vnd.oasis.opendocument.presentation-template" = [ "impress.desktop" ];
      "application/vnd.openxmlformats-officedocument.presentationml.presentation" = [ "impress.desktop" ];
      "application/vnd.openxmlformats-officedocument.presentationml.template" = [ "impress.desktop" ];
    };
  };
}
