{ lib, ... }:

{
  home.stateVersion = "26.11"; # Match your NixOS release; don't change it later.

  programs.neovim.enable = lib.mkDefault true;

  imports = [
    ./fihnn/nvim.nix
    ./fihnn/flameshot.nix
  ];

}
