# Ensimag VPN (student profile, works over eduroam / any internet access).
# Sources: https://ensidoc.ensimag.fr/outils_ensimag/vpn/vpn_ensimag/
#
# Usage:
#   1. Create the credentials file (agalan login + password, 2 lines):
#        sudo install -m 600 /dev/null /etc/ensimag-vpn.auth
#        sudo sh -c 'printf "your-agalan-login\nyour-password\n" > /etc/ensimag-vpn.auth'
#   2. Connect:    sudo systemctl start openvpn-ensimag
#      Disconnect: sudo systemctl stop openvpn-ensimag
{ config, lib, pkgs, ... }:

{
  # Let wheel users start/stop the Ensimag VPN unit without a password
  # (used by the waybar VPN menu).
  security.polkit = {
    enable = true;
    extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (subject.isInGroup("wheel") &&
            action.id == "org.freedesktop.systemd1.manage-units" &&
            action.lookup("unit") == "openvpn-ensimag.service") {
          return polkit.Result.YES;
        }
      });
    '';
  };

  environment.systemPackages = with pkgs; [
    openvpn
  ];

  services.openvpn.servers.ensimag = {
    autoStart = false;
    updateResolvConf = true;

    config = ''
      config ${./ensimag-etu.ovpn}
      auth-user-pass /etc/ensimag-vpn.auth
    '';
  };
}
