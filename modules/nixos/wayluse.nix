{ inputs, lib, pkgs, username, ... }:

let
  package = inputs.wayluse.packages.${pkgs.stdenv.hostPlatform.system}.default;
  cliPackage = inputs.wayluse-cli.packages.${pkgs.stdenv.hostPlatform.system}.default;
  mcpPort = 17890;
  # Configure once with tailscale serve --bg --https=443 --set-path=/mcp http://127.0.0.1:17891/mcp.
  proxyPort = 17891;
  proxyConfig = pkgs.writeText "wayluse.Caddyfile" ''
    {
      admin off
      auto_https off
    }

    http://:${toString proxyPort} {
      bind 127.0.0.1
      reverse_proxy /mcp 127.0.0.1:${toString mcpPort} {
        header_up Host {upstream_hostport}
      }
    }
  '';
in
{
  home-manager.users.${username} = {
    home.packages = [ cliPackage ];

    systemd.user.services = {
      wayluse = {
        Unit = {
          Description = "Wayluse session daemon";
          After = [ "graphical-session-pre.target" ];
          PartOf = [ "graphical-session.target" ];
          Wants = [ "wayluse-mcp-proxy.service" ];
        };
        Service = {
          # Use a separate control socket so the local default daemon can coexist.
          ExecStart = "${lib.getExe package} daemon -n mcp -q --mcp ${toString mcpPort}";
          Restart = "on-failure";
          RestartSec = "1s";
        };
        Install.WantedBy = [ "graphical-session.target" ];
      };

      # Serve preserves the tailnet Host. Forward the loopback Host that Wayluse expects.
      wayluse-mcp-proxy = {
        Unit = {
          Description = "Wayluse MCP loopback proxy";
          After = [ "wayluse.service" ];
          PartOf = [ "wayluse.service" ];
        };
        Service = {
          ExecStart = "${lib.getExe pkgs.caddy} run --config ${proxyConfig} --adapter caddyfile";
          Restart = "on-failure";
          RestartSec = "1s";
        };
      };
    };
  };
}
