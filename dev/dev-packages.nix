{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    shellify
  ];
}
