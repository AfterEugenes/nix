{
  description = "fihnn's NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { nixpkgs, ... }:
    let
      system = "x86_64-linux"; # Use "aarch64-linux" on ARM Linux.
    in
    {
      nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
        inherit system;

        modules = [
          # PC related
          ./hosts/thinkpad

          # common configs for utilities
          ./utilities.nix
          ./users.nix
          ./desktop.nix
          ./waybar.nix

          # packages and apps
          ./minimal-packages.nix

          # folders
          ./terminal
          ./cysec
          ./office
          ./social
          ./games

          # all vpn configurations
          ./vpn

          # Allow unfree packages
          { nixpkgs.config.allowUnfree = true; }
        ];
      };
    };
}
