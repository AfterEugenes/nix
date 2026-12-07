{
  imports = [
    ./terminal-packages.nix
  ];

  programs.nano.defaultEditor = false;
  environment.variables.EDITOR = "nvim";
  environment.variables.VISUAL = "nvim";
}
