{
  imports = [
    # pc specific
    ./locale.nix
    ./boot.nix
    ./audio.nix

    # common configs for utilities
    ./networking.nix
    ./users.nix
    ./desktop.nix
    ./printing.nix
    ./ssh.nix
    ./waybar.nix
    ./notifications.nix

    # packages and apps
    ./nvim.nix
    ./common-packages.nix
    ./burpsuite
    ./pentesting-packages.nix

    ./vpn
  ];

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;
}
