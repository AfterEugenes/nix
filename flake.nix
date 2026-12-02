{
  description = "fihnn's NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    pi.url = "github:lukasl-dev/pi.nix";
  };

  outputs =
    { nixpkgs, pi, ... }:
    let
      system = "x86_64-linux"; # Use "aarch64-linux" on ARM Linux.
    in
    {
      nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
        inherit system;

        modules = [
          ./hosts/thinkpad
          ./imports.nix
          pi.nixosModules.default
        ];
      };
    };
}
