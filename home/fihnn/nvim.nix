{ pkgs, ... }:

{
  home.packages = with pkgs; [
    nixfmt
    statix
    stylua
    nil # LSP server required by vim.lsp.enable('nil_ls')
  ];

  programs.neovim = {
    enable = true;
    defaultEditor = true;

    plugins = with pkgs.vimPlugins; [
      mini-nvim
      ts-comments-nvim
      tokyonight-nvim
      grug-far-nvim
      which-key-nvim
      gitsigns-nvim
      trouble-nvim
      todo-comments-nvim
      conform-nvim
      nvim-lint
      nvim-lspconfig
      (nvim-treesitter.withAllGrammars)
      nui-nvim
      lualine-nvim
      snacks-nvim
      noice-nvim
      aerial-nvim
      telescope-nvim
      vim-illuminate
      typst-preview-nvim
      render-markdown-nvim
    ];

    initLua = builtins.replaceStrings [ "@ARTWORK_DIR@" ] [ "${./artworks}" ] (
      builtins.readFile ./nvim.lua + builtins.readFile ./shortcuts.lua
    );
  };
}
