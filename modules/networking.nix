{ config, pkgs, ... }:

{
  # Enable networking
  networking.networkmanager.enable = true;

  # Mullvad VPN (daemon + GUI app)
  services.mullvad-vpn = {
    enable = true;
    gui.enable = true;
  };
}
