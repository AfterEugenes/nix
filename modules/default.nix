{
  imports = [
    ./boot.nix
    ./locale.nix
    ./networking.nix
    ./desktop.nix
    ./audio.nix
    ./printing.nix
    ./packages.nix
    ./users.nix
    ./waybar.nix

    ./vpn
  ];

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;
}
