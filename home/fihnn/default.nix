{ ... }:
{
  home.stateVersion = "26.11"; # Match your NixOS release; don't change it later.

  imports = [
    ./flameshot.nix
    ./nvim.nix
    ./kitty.nix
  ];
}
