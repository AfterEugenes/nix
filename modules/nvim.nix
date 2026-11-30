{ config, pkgs, ... }:

{
  programs.neovim = {
    enable = true;
    defaultEditor = true;
    configure = {
      packages.myPlugins.start = with pkgs.vimPlugins; [
        mini-nvim
	ts-comments-nvim
      ];

      customLuaRC = ''
        require('mini.pairs').setup()
	require('mini.ai').setup()
	require('ts-comments').setup()
      '';
    };
  };
}
