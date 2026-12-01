{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    nixfmt
    statix
    stylua
    nil # LSP server required by vim.lsp.enable('nil_ls')
  ];

  programs.neovim = {
    enable = true;
    defaultEditor = true;

    configure = {
      packages.myPlugins.start = with pkgs.vimPlugins; [
        mini-nvim
        ts-comments-nvim
        tokyonight-nvim
        grug-far-nvim
        flash-nvim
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
      ];

      customLuaRC = ''
              			vim.opt.number = true
        			vim.opt.relativenumber = true
        			vim.opt.clipboard = 'unnamedplus'

                                -- recorded so the dashboard can show load time without lazy.nvim
                                vim.g.snacks_load_start = vim.uv.hrtime()

                                vim.g.mapleader = ' '
                                vim.g.maplocalleader = ' '

                                require('mini.pairs').setup()
                                require('mini.ai').setup()
                                require('mini.icons').setup()
                                require('ts-comments').setup()

                                require('tokyonight').setup({
                                  style = 'moon',
                                })
                                vim.cmd.colorscheme 'tokyonight'

                                require('grug-far').setup()
                                require('flash').setup()
                                require('which-key').setup()
                                require('gitsigns').setup()
                                require('trouble').setup()
                                require('todo-comments').setup()

                                require('conform').setup({
                                  formatters_by_ft = {
                                    nix = { 'nixfmt' },
                                    lua = { 'stylua' },
                                  },
                                  formatters = {
                                    -- nixfmt: bare stdin invocation is deprecated, it wants an explicit `-`
                                    nixfmt = {
                                      command = 'nixfmt',
                                      args = { '-' },
                                    },
                                  },
                                  format_on_save = {
                                    timeout_ms = 500,
                                    lsp_format = 'fallback',
                                  },
                                })

                                local lint = require('lint')
                                  lint.linters_by_ft = {
                                  nix = { 'statix' },
                        	}

                                vim.api.nvim_create_autocmd({ 'BufWritePost' }, {
                                  callback = function()
                                  lint.try_lint()
                                  end,
                                })

                                -- nil prompts "Some flake inputs are not available. Fetch them now?"
                                -- on every flake.nix; auto-fetch them instead of asking.
                                -- NOTE: the key is nil.nix.flake.autoArchive (not nil.flake.*):
                                -- nil's settings schema is nix/binary, nix/flake/autoArchive, ...
                                vim.lsp.config('nil_ls', {
                                  settings = {
                                    ['nil'] = {
                                      nix = {
                                        flake = {
                                          autoArchive = true,
                                        },
                                      },
                                    },
                                  },
                                })
                                vim.lsp.enable('nil_ls')
                                vim.api.nvim_create_autocmd('FileType', {
                                  pattern = {'lua', 'nix', 'bash', 'markdown'},
                                  callback = function(args)
                                  vim.treesitter.start(args.buf)
                                  end,
                                })

                                require('lualine').setup({})

                                local artwork_dir = "${./artworks}"
                		local artwork_files = vim.fn.glob(artwork_dir .. '/*.txt', false, true)
                		local headers = {}
                                
                		for _, file in ipairs(artwork_files) do
                		  headers[#headers + 1] = table.concat(vim.fn.readfile(file), '\n')
                		end

                		math.randomseed(os.time())

                		local header = #headers > 0
                  		  and headers[math.random(#headers)]
                  		  or 'No artwork files found'

                                require('snacks').setup({
                                  explorer = { enabled = true },
                                  picker = { enabled = true },
                                  dashboard = {
                        	    enabled = true,
                        	    preset = {
                        	      header = header,
                        	      
                                      keys = {
                                        { icon = ' ', key = 'f', desc = 'Find File',
                                          action = ':lua Snacks.picker.files()' },
                                        { icon = ' ', key = 'n', desc = 'New File',
                                          action = ':ene | startinsert' },
                                        { icon = ' ', key = 'g', desc = 'Find Text',
                                          action = ':lua Snacks.picker.grep()' },
                                        { icon = ' ', key = 'r', desc = 'Recent Files',
                                          action = ':lua Snacks.picker.recent()' },
                                        { icon = ' ', key = 'e', desc = 'File Explorer',
                                          action = ':lua Snacks.explorer()' },
                                        { icon = ' ', key = 'c', desc = 'Neovim Config',
                                          action = ":lua Snacks.picker.files({ cwd = vim.fn.stdpath('config') })" },
                                        { icon = ' ', key = 'q', desc = 'Quit',
                                          action = ':qa' },
                                      },
                        	    },
                        	    sections = {
                                      { section = 'header' },
                                      { section = 'keys', gap = 1, padding = 1 },
                                      {
                                        function()
                                          local ms = math.floor((vim.uv.hrtime() - vim.g.snacks_load_start) / 1e5 + 0.5) / 10
                                          return {
                                            align = 'center',
                                            text = {
                                              { 'Neovim loaded in ', hl = 'footer' },
                                              { ms .. 'ms', hl = 'special' },
                                            },
                                          }
                                        end,
                                      },
                                    },
                        	  },
                                })

                                vim.keymap.set('n', '<leader>e', function()
                                  Snacks.explorer({ cwd = vim.fn.getcwd() })
                                end, { desc = 'File explorer' })

                                vim.keymap.set('n', '<leader><space>', function()
                                  Snacks.picker.files()
                                end, { desc = 'Find files' })

                                vim.keymap.set('n', '<leader>m', function()
                                  Snacks.dashboard.open()
                                end, { desc = 'Open main menu' })
      '';
    };
  };
}
