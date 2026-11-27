{ config, pkgs, ... }:

{
  # Define a user account. Don't forget to set a password with `passwd`.
  users.users."fihnn" = {
    isNormalUser = true;
    description = "fihnn";
    extraGroups = [ "networkmanager" "wheel" ];

    packages = with pkgs; [
      kdePackages.kate
    ];
  };
}
