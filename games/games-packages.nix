{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # games
    steam
  ];
}
