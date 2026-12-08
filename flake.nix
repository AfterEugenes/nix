{
  description = "fihnn's NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, home-manager, ... }:
    let
      system = "x86_64-linux"; # Use "aarch64-linux" on ARM Linux.

      commonModules = [
        home-manager.nixosModules.default
        # common configs
        ./utilities.nix
        ./users.nix
        ./desktop.nix
        ./waybar.nix
        ./minimal.nix
      ];

      mkConfig =
        profileModules:
        nixpkgs.lib.nixosSystem {
          inherit system;
          modules = commonModules ++ profileModules;
        };
    in
    {
      nixosConfigurations = {
        thinkpad = mkConfig [
          # hardware configuration
          ./hosts/thinkpad

          # code and work
          ./terminal
          ./cysec
          ./office
          ./dev

          # other
          ./social
          ./vpn
        ];

        tower = mkConfig [
          # temporary until hardware is here
          ./hosts/thinkpad

          #code and work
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
