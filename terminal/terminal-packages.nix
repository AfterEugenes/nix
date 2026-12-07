{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    wget
    yazi
    pi-coding-agent
  ];
}
