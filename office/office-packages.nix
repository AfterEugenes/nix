{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # extra utilities
    thunderbird
    kdePackages.dolphin
    kdePackages.qtsvg # dolphin svg icons
  ];

  # fonts for thunderbird's modules
  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-color-emoji
    liberation_ttf
  ];

  # mullvad
  services.mullvad-vpn = {
    enable = true;
    gui.enable = true;
  };

}
