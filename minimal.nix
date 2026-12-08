{ config, pkgs, ... }:

{
  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  environment.systemPackages = with pkgs; [
    # minimal
    # alacritty
    wl-clipboard
    neovim
    git
    firefox
    kitty
  ];

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.users.fihnn = import ./home/fihnn;

  # make neovim default editor
  programs.neovim.defaultEditor = true;
}
