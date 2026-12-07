{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    yazi
    pi-coding-agent
  ];
}
