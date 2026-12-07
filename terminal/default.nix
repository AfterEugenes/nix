{
  imports = [
    ./terminal-packages.nix
  ];

  # Keep these three lines: programs.nano (enabled by default in NixOS) also
  # claims EDITOR, and without disabling it the system comes up with
  # EDITOR=nano no matter what programs.neovim.defaultEditor says.
  programs.nano.defaultEditor = false;
  environment.variables.EDITOR = "nvim";
  environment.variables.VISUAL = "nvim";
}
