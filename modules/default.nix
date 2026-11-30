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
    ./nvim.nix
    ./ssh.nix

    ./vpn
  ];

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;
}
