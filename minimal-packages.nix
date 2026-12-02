{ config, pkgs, ... }:

{
  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  environment.systemPackages = with pkgs; [
    # minimal
    vim
    wget
    git
    firefox
    alacritty
    wl-clipboard # Copy/Paste functionality.
  ];

}
