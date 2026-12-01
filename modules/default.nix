{
  imports = [
    # pc specific
    ./locale.nix

    # common configs for utilities
    ./utilities.nix
    ./users.nix
    ./desktop.nix
    ./ssh.nix
    ./waybar.nix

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
