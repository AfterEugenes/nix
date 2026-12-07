{ config, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./sound.nix
    ./graphics.nix
    ./power.nix
  ];

  networking.hostName = "thinkpad";

  system.stateVersion = "26.05";
}
