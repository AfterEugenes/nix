{ config, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./sound.nix
    ./graphics.nix
    ./power.nix
  ];

  networking.hostName = "thinkpad";

  # Map ~/Pictures to the existing /Persistent/Pictures directory via a bind
  # mount so ~/Pictures and XDG_PICTURES_DIR ($HOME/Pictures) both resolve
  # there without modifying or overwriting /Persistent/Pictures.
  fileSystems."/home/fihnn/Pictures" = {
    device = "/Persistent/Pictures";
    fsType = "none";
    depends = [ "/Persistent" ];
    options = [ "bind" ];
  };

  system.stateVersion = "26.05";
}
