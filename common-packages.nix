{ config, pkgs, ... }:

{
  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  environment.systemPackages = with pkgs; [
    vim
    wget
    git
    firefox
    thunderbird
    alacritty
    kdePackages.dolphin
    kdePackages.qtsvg # dolphin svg icons

    # chat & privacy apps
    discord
    signal-desktop
    mullvad-browser

    # games
    steam

    # sway
    wl-clipboard # Copy/Paste functionality.
    mako # Notification utility.

  ];

  # Pi coding agent
  programs.pi.coding-agent.enable = true;

  # mullvad
  services.mullvad-vpn = {
    enable = true;
    gui.enable = true;
  };

}
