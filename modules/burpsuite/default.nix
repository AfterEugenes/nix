# NixOS module: installs Burp Suite Professional (see ./package.nix).
#
# Requires ./loader.jar to exist (see the `loaderJar` argument in package.nix).
{ pkgs, ... }:

{
  environment.systemPackages = [
    (pkgs.callPackage ./package.nix { })
  ];
}
