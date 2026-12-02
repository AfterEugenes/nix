{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # extra utilities
    thunderbird
    kdePackages.dolphin
    kdePackages.qtsvg # dolphin svg icons
  ];

  # mullvad
  services.mullvad-vpn = {
    enable = true;
    gui.enable = true;
  };

}
