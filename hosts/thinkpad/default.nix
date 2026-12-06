{ config, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./sound.nix
    ./graphics.nix
  ];

  networking.hostName = "nixos";

  system.stateVersion = "26.05";
}
