{
  description = "fihnn's NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    antigravity-nix = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, home-manager, ... }@inputs:
    let
      system = "x86_64-linux"; # Use "aarch64-linux" on ARM Linux.
      specialArgs = { inherit inputs; };

      commonModules = [
        home-manager.nixosModules.default
        # common configs
        ./utilities.nix
        ./users.nix
        ./minimal.nix
      ];

      mkConfig =
        profileModules:
        nixpkgs.lib.nixosSystem {
          inherit system specialArgs;
          modules = commonModules ++ profileModules;
        };
    in
    {
      nixosConfigurations = {
        thinkpad = mkConfig [
          # hardware configuration
          ./hosts/thinkpad

          # code and work
          ./graphical
          ./terminal
          ./cysec
          ./office
          ./dev

          # other
          ./social
          ./vpn
          ./games
        ];

        tower = mkConfig [
          # temporary until hardware is here
          ./hosts/thinkpad

          #code and work
          ./graphical
          ./terminal
          ./office

          #other
          ./social
          ./games
          ./vpn
        ];
      };
    };
}
