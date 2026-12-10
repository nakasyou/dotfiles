{
  stdenvNoCC,
  fetchurl,
  brotli,
  gnutar,
  makeDesktopItem,
  steam-run,
}:

let
  pname = "sunbird";
  version = "0.8.0";
  discordVersion = "2.0.100825";

  discordDistro = fetchurl {
    url = "https://development.dl2.discordapp.net/distro/phoenix/development/linux/x64/${discordVersion}/full.distro";
    hash = "sha256-DXwvix5nLvluDtKT46Urf/IEvJfuE2pXh/3+V73aVAI=";
  };

  loader = fetchurl {
    url = "https://github.com/sunbird-tools/sunbird/releases/download/v${version}/libphoenix-linux-x86_64.so";
    hash = "sha256-oATc3veZGv+tT30+uqU2FXZuZ3Tm5eCVXvt7J48EuLA=";
  };

  fontRegular = fetchurl {
    url = "https://github.com/notofonts/noto-cjk/raw/main/Sans/OTF/Japanese/NotoSansCJKjp-Regular.otf";
    hash = "sha256-aKP8mIALKiezcfL7eZkdrzYzvYkwnU/6ppRv1YfzdbU=";
  };

  fontMedium = fetchurl {
    url = "https://github.com/notofonts/noto-cjk/raw/main/Sans/OTF/Japanese/NotoSansCJKjp-Medium.otf";
    hash = "sha256-3VI+WA40E8SAstcBv2TlNMIPhBnjz7akTCvc2NKmwFI=";
  };

  fontBold = fetchurl {
    url = "https://github.com/notofonts/noto-cjk/raw/main/Sans/OTF/Japanese/NotoSansCJKjp-Bold.otf";
    hash = "sha256-5T3LDcspIuRdAarh69LzgruB1CKbGLa4g70XBnivH3Y=";
  };

  desktopItem = makeDesktopItem {
    name = "com.discord.libdiscord";
    desktopName = "Sunbird";
    comment = "Discord with Sunbird";
    exec = "sunbird %U";
    icon = "com.discord.libdiscord";
    startupWMClass = "com.discord.libdiscord";
    categories = [
      "Network"
      "InstantMessaging"
    ];
    mimeTypes = [ "x-scheme-handler/discord" ];
  };

  gateOnlyDesktopItem = makeDesktopItem {
    name = "sunbird-gate-only";
    desktopName = "Sunbird (access gate only)";
    comment = "Discord past the access gate, without plugins";
    exec = "sunbird --no-runtime %U";
    icon = "com.discord.libdiscord";
    categories = [
      "Network"
      "InstantMessaging"
    ];
  };
in
stdenvNoCC.mkDerivation {
  inherit pname version;

  dontUnpack = true;
  dontBuild = true;
  dontFixup = true;

  nativeBuildInputs = [
    brotli
    gnutar
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p \
      "$out/bin" \
      "$out/lib/sunbird" \
      "$out/opt/discord-phoenix" \
      "$out/share/sunbird/fonts" \
      "$out/share/applications"

    brotli -dc < ${discordDistro} | tar -x -C "$out/opt/discord-phoenix" --strip-components=1 files
    echo "${discordVersion}" > "$out/opt/discord-phoenix/.install-discord"

    cp ${loader} "$out/lib/sunbird/libphoenix.so"

    cp ${fontRegular} "$out/share/sunbird/fonts/NotoSansCJKjp-Regular.otf"
    cp ${fontMedium} "$out/share/sunbird/fonts/NotoSansCJKjp-Medium.otf"
    cp ${fontBold} "$out/share/sunbird/fonts/NotoSansCJKjp-Bold.otf"

    # GPUI renders Variable Font NotoSansCJK-VF at its thinnest master; prefer static OTFs.
    cat > "$out/share/sunbird/fonts.conf" <<EOF
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
      <dir>$out/share/sunbird/fonts</dir>
      <selectfont>
        <rejectfont>
          <glob>*NotoSansCJK-VF*</glob>
          <glob>*NotoSansMonoCJK-VF*</glob>
        </rejectfont>
      </selectfont>
    </fontconfig>
    EOF

    cat > "$out/bin/sunbird" <<EOF
    #!/bin/sh
    set -eu
    if [ -z "\''${XDG_RUNTIME_DIR:-}" ] && [ -d "/run/user/\$(id -u)" ]; then
      export XDG_RUNTIME_DIR="/run/user/\$(id -u)"
    fi
    if [ -z "\''${WAYLAND_DISPLAY:-}" ] && [ -n "\''${XDG_RUNTIME_DIR:-}" ]; then
      for sock in "\$XDG_RUNTIME_DIR"/wayland-[0-9]*; do
        [ -S "\$sock" ] || continue
        export WAYLAND_DISPLAY="\''${sock##*/}"
        break
      done
    fi
    while [ "\''${1:-}" = "--no-runtime" ] || [ "\''${1:-}" = "--gate-only" ]; do
      export SUNBIRD_GATE_ONLY=1
      shift
    done
    export FONTCONFIG_FILE="$out/share/sunbird/fonts.conf"
    export LD_PRELOAD="$out/lib/sunbird/libphoenix.so\''${LD_PRELOAD:+:\$LD_PRELOAD}"
    exec ${steam-run}/bin/steam-run "$out/opt/discord-phoenix/bin/discord-phoenix" "\$@"
    EOF
    chmod +x "$out/bin/sunbird"

    install -Dm644 ${desktopItem}/share/applications/com.discord.libdiscord.desktop \
      "$out/share/applications/com.discord.libdiscord.desktop"
    install -Dm644 ${gateOnlyDesktopItem}/share/applications/sunbird-gate-only.desktop \
      "$out/share/applications/sunbird-gate-only.desktop"

    runHook postInstall
  '';

  meta = {
    description = "Client modification and plugin platform for Discord Phoenix";
    homepage = "https://github.com/sunbird-tools/sunbird";
    platforms = [ "x86_64-linux" ];
    mainProgram = "sunbird";
  };
}
