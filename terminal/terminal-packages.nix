{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    neovim
    yazi
    pi-coding-agent
  ];
}
