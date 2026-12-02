{
  imports = [
    # pc specific
    ./locale.nix

    # common configs for utilities
    ./utilities.nix
    ./users.nix
    ./desktop.nix
    ./waybar.nix

    # packages and apps
    ./nvim.nix
    ./common-packages.nix
    ./cysec

    # all vpn configurations
    ./vpn
  ];

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;
}
