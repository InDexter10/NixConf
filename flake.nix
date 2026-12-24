{
  description = "NixOS & Home Manager 26.11 configuration for msi workstation";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";

    # Yalnizca Claude ve agy buradan gelir (system/agents/jail.nix). Sik surum cikarirlar; kanallar master'i
    # gunlerce geriden izleyebilir. Guncelleme: nix flake update nixpkgs-agents
    nixpkgs-agents.url = "github:NixOS/nixpkgs/master";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=v0.8.0";

    # Bubblewrap tabanli deklaratif sandbox kutuphanesi (system/agents/jail.nix).
    jail-nix.url = "sourcehut:~alexdavid/jail.nix";
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-agents,
      home-manager,
      nix-flatpak,
      jail-nix,
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};

      # Kapali kaynakli olan yalnizca bu iki paket; sistemin geri kalaninda unfree kapalidir.
      overlay-agents = final: _: {
        agentPackages = {
          inherit
            (import nixpkgs-agents {
              inherit (final.stdenv.hostPlatform) system;
              config.allowUnfreePredicate =
                pkg:
                builtins.elem (nixpkgs.lib.getName pkg) [
                  "claude-code"
                  "antigravity-cli"
                ];
            })
            claude-code
            antigravity-cli
            ;
        };
      };
    in
    {
      formatter.${system} = pkgs.nixfmt;

      nixosConfigurations.msi = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit jail-nix;
        };

        modules = [
          {
            nixpkgs.config.allowUnfree = false;
            nixpkgs.overlays = [ overlay-agents ];
            system.configurationRevision = self.rev or self.dirtyRev or "dirty";
          }
          ./system/default.nix
        ];
      };

      homeConfigurations.dex = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [
          nix-flatpak.homeManagerModules.nix-flatpak
          ./home-manager/dex.nix
        ];
      };
    };
}
