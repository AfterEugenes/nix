{ config, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./sound.nix

    ../../modules
  ];

  networking.hostName = "nixos";

  system.stateVersion = "26.05";
}
