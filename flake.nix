{
  description = "NixOS and Home Manager configuration for nakasyou";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-desktop-apps.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nixpkgs-proton-vpn.url = "github:NixOS/nixpkgs/2786a2a72088ecf32aea5b3ec52099e6a7cff78f";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    codex-desktop-linux.url = "github:ilysenko/codex-desktop-linux";
    nix-darwin = {
      url = "github:LnL7/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    moonbit-overlay.url = "github:moonbit-community/moonbit-overlay";
    nix-vite-plus.url = "github:ryoppippi/nix-vite-plus";
    llm-agents.url = "github:numtide/llm-agents.nix";
    devin-cli = {
      url = "github:broady/nix-devin-cli";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    openai-secure-tunnel-nix = {
      url = "github:nakasyou/openai-secure-tunnel-nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nix-darwin.follows = "nix-darwin";
    };
    shojiwm.url = "github:bea4dev/ShojiWM";
    dms.url = "github:AvengeMedia/DankMaterialShell";
    wayluse.url = "github:nakasyou/wayluse/2a7c4bfab1f768283806c878f55fe01b0ccf80a2";
    wayluse-cli.url = "github:nakasyou/wayluse/07be17e6006c9379d02e7e388cf2d381a644715f";
    local-mcp = {
      url = "github:nakasyou/local-mcp/826bba94edb1eabc1739ea1f9640f03ee4630081";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    twitter-api-safe-relay = {
      url = "github:fa0311/twitter_api_safe_relay";
      flake = false;
    };
    twitter-api-safe-relay-mcp = {
      url = "github:nakasyou/twitter_api_safe_relay_mcp";
      flake = false;
    };
  };

  outputs = inputs@{ nixpkgs, home-manager, moonbit-overlay, nix-vite-plus, llm-agents, ... }:
    let
      username = "nakasyou";
      linuxSystem = "x86_64-linux";
      darwinSystem = "aarch64-darwin";

      mkNixosHost = { hostname, system ? linuxSystem, modules }:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {
            inherit hostname inputs username;
          };
          modules = modules ++ [
            home-manager.nixosModules.home-manager
            inputs.codex-desktop-linux.nixosModules.default
            {
              nixpkgs.overlays = [
                moonbit-overlay.overlays.default
                nix-vite-plus.overlays.default
                llm-agents.overlays.shared-nixpkgs
              ];
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.extraSpecialArgs = {
                inherit inputs;
              };
              home-manager.users.${username} = import ./users/nakasyou/home.nix;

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
            }
          ];
        };

      mkDarwinHost = { hostname, system ? darwinSystem, modules }:
        inputs.nix-darwin.lib.darwinSystem {
          inherit system;
          specialArgs = {
            inherit hostname inputs username;
          };
          modules = modules;
        };
    in {
      packages.${darwinSystem} = {
        twitter-api-safe-relay = nixpkgs.legacyPackages.${darwinSystem}.callPackage ./pkgs/twitter-api-safe-relay.nix {
          src = inputs.twitter-api-safe-relay;
        };
        twitter-api-safe-relay-mcp = nixpkgs.legacyPackages.${darwinSystem}.callPackage ./pkgs/twitter-api-safe-relay-mcp.nix {
          src = inputs.twitter-api-safe-relay-mcp;
        };
      };

      nixosConfigurations.p14s = mkNixosHost {
        hostname = "p14s";
        modules = [ ./hosts/p14s ];
      };

      darwinConfigurations.mac-mini = mkDarwinHost {
        hostname = "mac-mini";
        modules = [ ./hosts/mac-mini ];
      };
    };
}
