{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # chat
    discord
    signal-desktop
    mullvad-browser
  ];
}
