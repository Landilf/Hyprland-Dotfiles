{
  description = "NixOS with home-manager btw";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-26.11";
    # Independently locked source for expensive-to-build packages.
    nixpkgs-heavy.url = "github:nixos/nixpkgs?ref=nixos-26.05";
    nixpkgs-ollama.url = "github:nixos/nixpkgs?ref=nixos-26.05";

    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager.url = "github:nix-community/home-manager/release-26.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    prism-cracked.url = "github:Diegiwg/PrismLauncher-Cracked";

    matugen = {
      url = "github:InioX/Matugen?ref=refs/tags/v3.1.0";
    };

    quickshell-overview = {
      url = "github:Shanu-Kumawat/quickshell-overview";
      flake = false;
    };

    qs-vpets = {
      url = "github:jesperls/qs-vpets";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      home-manager,
      nixpkgs-unstable,
      prism-cracked,
      ...
    }:
    {
      nixosConfigurations.nix-btw = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = {
          inherit inputs;
          system = "x86_64-linux";

          pkgs-unstable = import nixpkgs-unstable {
            system = "x86_64-linux";
            config.allowUnfree = true;
          };
          pkgs-heavy = import inputs.nixpkgs-heavy {
            system = "x86_64-linux";
            config.allowUnfree = true;
          };
          pkgs-ollama = import inputs.nixpkgs-ollama {
            system = "x86_64-linux";
            config.allowUnfree = true;
          };
        };

        modules = [
          ./configuration.nix
          home-manager.nixosModules.home-manager
          {
            home-manager.extraSpecialArgs = { inherit inputs; };
            home-manager.users.landilf = import ./home.nix;
          }
        ];
      };
    };
}
