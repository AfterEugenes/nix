{ config, pkgs, ... }:

{
  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  environment.systemPackages = with pkgs; [
    vim
    neovim
    wget
    git
    firefox
    thunderbird
    alacritty

    # chat & privacy apps
    discord
    signal-desktop
    mullvad-browser

    # sway
    wl-clipboard # Copy/Paste functionality.
    mako # Notification utility.
  ];

  # Pi coding agent
  programs.pi.coding-agent.enable = true;
}
