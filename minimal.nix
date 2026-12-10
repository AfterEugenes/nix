{ config, pkgs, ... }:

{
  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  environment.systemPackages = with pkgs; [
    # minimal
    # alacritty
    wl-clipboard
    neovim
    git
    firefox
    kitty
  ];

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # Nix daemon/CLI settings (written to /etc/nix/nix.conf)
  nix.settings = {
    # enable "nix" subcommands and flakes without warnings
    experimental-features = [
      "nix-command"
      "flakes"
    ];

    # silence "warning: Git tree '/etc/nixos' is dirty"
    warn-dirty = false;
  };

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.users.fihnn = import ./home/fihnn;

  # make neovim default editor
  programs.neovim.defaultEditor = true;

}
