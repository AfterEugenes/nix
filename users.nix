{ config, pkgs, ... }:

{
  # Define a user account.
  users.users."fihnn" = {
    isNormalUser = true;
    description = "fihnn";
    extraGroups = [
      "networkmanager"
      "wheel"
      "docker" # for exegol, see pentesting-packages.nix
    ];

    packages = with pkgs; [
      kdePackages.kate
    ];
  };
}
