{ pkgs, inputs, ... }:

let
  system = pkgs.stdenv.hostPlatform.system;
in
{
  environment.systemPackages = [
    pkgs.wget
    pkgs.yazi
    pkgs.pi-coding-agent
    pkgs.bubblewrap
    inputs.antigravity-nix.packages.${system}.default
    inputs.antigravity-nix.packages.${system}.google-antigravity-ide
    inputs.antigravity-nix.packages.${system}.google-antigravity-cli
  ];
}
