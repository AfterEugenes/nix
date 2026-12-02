{ pkgs, ... }:

{
  imports = [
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
    ./code
    ./cysec
    ./office
    ./social
    ./games

    # all vpn configurations
    ./vpn
  ];

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

}
