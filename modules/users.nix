{ config, pkgs, ... }:

{
  # Define a user account. Don't forget to set a password with `passwd`.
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
