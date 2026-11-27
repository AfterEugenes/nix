{ config, pkgs, ... }:

{
  # Enable networking
  networking.networkmanager.enable = true;

  # DNS: keep the resolvconf-based setup (NetworkManager -> /etc/resolv.conf).
  # services.mullvad-vpn enables systemd-resolved by default, which makes NixOS
  # drop resolvconf; that breaks the Ensimag VPN's `update-resolv-conf` DNS hook
  # (and the VPN would connect without working name resolution). Mullvad works
  # fine through resolvconf as well.
  services.resolved.enable = false;
  networking.resolvconf.enable = true;

  # Mullvad VPN (daemon + GUI app)
  services.mullvad-vpn = {
    enable = true;
    gui.enable = true;
  };
}
