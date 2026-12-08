vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.clipboard = "unnamedplus"

-- recorded so the dashboard can show load time without lazy.nvim
vim.g.snacks_load_start = vim.uv.hrtime()

vim.g.mapleader = " "
vim.g.maplocalleader = " "

require("mini.pairs").setup()
require("mini.ai").setup()
require("mini.icons").setup()
require("mini.git").setup()
require("mini.surround").setup()

require("ts-comments").setup()

require("tokyonight").setup({
	style = "moon",
})
vim.cmd.colorscheme("tokyonight")

require("grug-far").setup()
require("which-key").setup()
require("gitsigns").setup()
require("trouble").setup()
require("todo-comments").setup()

require("conform").setup({
	formatters_by_ft = {
		nix = { "nixfmt" },
		lua = { "stylua" },
	},
	formatters = {
		-- nixfmt: bare stdin invocation is deprecated, it wants an explicit `-`
		nixfmt = {
			command = "nixfmt",
			args = { "-" },
		},
	},
	format_on_save = {
		timeout_ms = 500,
		lsp_format = "fallback",
	},
})

local lint = require("lint")
lint.linters_by_ft = {
	nix = { "statix" },
}

vim.api.nvim_create_autocmd({ "BufWritePost" }, {
	callback = function()
		lint.try_lint()
	end,
})

-- nil prompts "Some flake inputs are not available. Fetch them now?"
-- on every flake.nix; auto-fetch them instead of asking.
-- NOTE: the key is nil.nix.flake.autoArchive (not nil.flake.*):
-- nil's settings schema is nix/binary, nix/flake/autoArchive, ...
vim.lsp.config("nil_ls", {
	settings = {
		["nil"] = {
			nix = {
				flake = {
					autoArchive = true,
				},
			},
		},
	},
})
vim.lsp.enable("nil_ls")
vim.api.nvim_create_autocmd("FileType", {
	pattern = { "lua", "nix", "bash", "markdown" },
	callback = function(args)
		vim.treesitter.start(args.buf)
	end,
})

-- Markdown renderers (md-render.nvim and friends) only draw their decorations
-- and hide the raw `![](...)` / `![[...]]` syntax when conceal is on; the
-- default conceallevel is 0, which makes them look like they "do nothing".
vim.api.nvim_create_autocmd("FileType", {
	pattern = "markdown",
	callback = function()
		vim.opt_local.conceallevel = 2
	end,
})

require("lualine").setup({})

local artwork_dir = "@ARTWORK_DIR@"
local artwork_files = vim.fn.glob(artwork_dir .. "/*.txt", false, true)
local headers = {}

for _, file in ipairs(artwork_files) do
	headers[#headers + 1] = table.concat(vim.fn.readfile(file), "\n")
end

math.randomseed(os.time())

local header = #headers > 0 and headers[math.random(#headers)] or "No artwork files found"

require("snacks").setup({
	explorer = { enabled = true },
	picker = { enabled = true },
	dashboard = {
		enabled = true,
		preset = {
			header = header,

			keys = {
				{ icon = " ", key = "f", desc = "Find File", action = ":lua Snacks.picker.files()" },
				{ icon = " ", key = "n", desc = "New File", action = ":ene | startinsert" },
				{ icon = " ", key = "g", desc = "Find Text", action = ":lua Snacks.picker.grep()" },
				{ icon = " ", key = "r", desc = "Recent Files", action = ":lua Snacks.picker.recent()" },
				{ icon = " ", key = "e", desc = "File Explorer", action = ":lua Snacks.explorer()" },
				{
					icon = " ",
					key = "c",
					desc = "Neovim Config",
					action = ":lua Snacks.picker.files({ cwd = vim.fn.stdpath('config') })",
				},
				{ icon = " ", key = "q", desc = "Quit", action = ":qa" },
			},
		},
		sections = {
			{ section = "header" },
			{ section = "keys", gap = 1, padding = 1 },
			{
				function()
					local ms = math.floor((vim.uv.hrtime() - vim.g.snacks_load_start) / 1e5 + 0.5) / 10
					return {
						align = "center",
						text = {
							{ "Neovim loaded in ", hl = "footer" },
							{ ms .. "ms", hl = "special" },
						},
					}
				end,
			},
		},
	},
})

require("noice").setup({
	-- Let Neovim show errors/messages natively instead of swallowing them into
	-- transient noice popups (that hid a startup crash). `:messages` and the
	-- usual "Press ENTER" error prompts work again; noice still handles the
	-- cmdline/palette UI below.
	messages = {
		enabled = false,
	},
	notify = {
		enabled = false,
	},
	lsp = {
		-- override markdown rendering so that **cmp** and other plugins use **Treesitter**
		override = {
			["vim.lsp.util.convert_input_to_markdown_lines"] = true,
			["vim.lsp.util.stylize_markdown"] = true,
			["cmp.entry.get_documentation"] = true, -- requires hrsh7th/nvim-cmp
		},
	},
	-- you can enable a preset for easier configuration
	presets = {
		bottom_search = true, -- use a classic bottom cmdline for search
		command_palette = true, -- position the cmdline and popupmenu together
		long_message_to_split = true, -- long messages will be sent to a split
		inc_rename = false, -- enables an input dialog for inc-rename.nvim
		lsp_doc_border = false, -- add a border to hover docs and signature help
	},
})

require("aerial").setup({})
require("telescope").setup({})

require("illuminate").configure({
	-- providers: provider used to get references in the buffer, ordered by priority
	providers = {
		"lsp",
		"treesitter",
		"regex",
	},
	-- delay: delay in milliseconds
	delay = 100,
	-- filetype_overrides: filetype specific overrides.
	-- The keys are strings to represent the filetype while the values are tables that
	-- supports the same keys passed to .configure except for filetypes_denylist and filetypes_allowlist
	filetype_overrides = {},
	-- filetypes_denylist: filetypes to not illuminate, this overrides filetypes_allowlist
	filetypes_denylist = {
		"dirbuf",
		"dirvish",
		"fugitive",
	},
	-- filetypes_allowlist: filetypes to illuminate, this is overridden by filetypes_denylist
	-- You must set filetypes_denylist = {} to override the defaults to allow filetypes_allowlist to take effect
	filetypes_allowlist = {},
	-- modes_denylist: modes to not illuminate, this overrides modes_allowlist
	-- See `:help mode()` for possible values
	modes_denylist = {},
	-- modes_allowlist: modes to illuminate, this is overridden by modes_denylist
	-- See `:help mode()` for possible values
	modes_allowlist = {},
	-- providers_regex_syntax_denylist: syntax to not illuminate, this overrides providers_regex_syntax_allowlist
	-- Only applies to the 'regex' provider
	-- Use :echom synIDattr(synIDtrans(synID(line('.'), col('.'), 1)), 'name')
	providers_regex_syntax_denylist = {},
	-- providers_regex_syntax_allowlist: syntax to illuminate, this is overridden by providers_regex_syntax_denylist
	-- Only applies to the 'regex' provider
	-- Use :echom synIDattr(synIDtrans(synID(line('.'), col('.'), 1)), 'name')
	providers_regex_syntax_allowlist = {},
	-- under_cursor: whether or not to illuminate under the cursor
	under_cursor = true,
	-- large_file_cutoff: number of lines at which to use large_file_config
	-- The `under_cursor` option is disabled when this cutoff is hit
	large_file_cutoff = 10000,
	-- large_file_config: config to use for large files (based on large_file_cutoff).
	-- Supports the same keys passed to .configure
	-- If nil, vim-illuminate will be disabled for large files.
	large_file_overrides = nil,
	-- min_count_to_highlight: minimum number of matches required to perform highlighting
	min_count_to_highlight = 1,
	-- should_enable: a callback that overrides all other settings to
	-- enable/disable illumination. This will be called a lot so don't do
	-- anything expensive in it.
	should_enable = function(bufnr)
		return true
	end,
	-- case_insensitive_regex: sets regex case sensitivity
	case_insensitive_regex = false,
	-- disable_keymaps: disable default keymaps
	disable_keymaps = false,
})

require("typst-preview").setup({
	-- Setting this true will enable logging debug information to
	-- `vim.fn.stdpath 'data' .. '/typst-preview/log.txt'`
	debug = false,

	-- Custom format string to open the output link provided with %s
	-- Example: open_cmd = 'firefox %s -P typst-preview --class typst-preview'
	open_cmd = nil,

	-- Custom port to open the preview server. Default is random.
	-- Example: port = 8000
	port = 0,

	-- Custom host to bind the preview server to.
	-- Note that '0.0.0.0' is not supported and [won't be](https://github.com/Myriad-Dreamin/tinymist/issues/2105)
	-- Example: host = '192.168.0.10'
	host = "127.0.0.1",

	-- Setting this to 'always' will invert black and white in the preview
	-- Setting this to 'auto' will invert depending if the browser has enable
	-- dark mode
	-- Setting this to '{"rest": "<option>","image": "<option>"}' will apply
	-- your choice of color inversion to images and everything else
	-- separately.
	invert_colors = "never",

	-- Only render the visible portion of the document.
	-- Improves performance significantly for large documents.
	-- Disable if you experience rendering issues.
	partial_rendering = true,

	-- Whether the preview will follow the cursor in the source file
	follow_cursor = true,

	-- Provide the path to binaries for dependencies.
	-- Setting this will skip the download of the binary by the plugin.
	-- Warning: Be aware that your version might be older than the one
	-- required.
	dependencies_bin = {
		tinymist = nil,
		websocat = nil,
	},

	-- A list of extra arguments (or nil) to be passed to previewer.
	-- For example, extra_args = { "--input=ver=draft", "--ignore-system-fonts" }
	extra_args = nil,

	-- This function will be called to determine the root of the typst project
	get_root = function(path_of_main_file)
		local root = os.getenv("TYPST_ROOT")
		if root then
			return root
		end

		-- Look for a project marker so imports from parent dirs stay inside root
		local main_dir = vim.fs.dirname(vim.fn.fnamemodify(path_of_main_file, ":p"))
		local found = vim.fs.find({ "typst.toml", ".git" }, { path = main_dir, upward = true })
		if #found > 0 then
			return vim.fs.dirname(found[1])
		end

		return main_dir
	end,

	-- This function will be called to determine the main file of the typst
	-- project.
	get_main_file = function(path_of_buffer)
		return path_of_buffer
	end,
})

-- render-markdown.nvim was replaced by md-render.nvim.
-- NOTE: Lua comments are `--`; `#` is the length operator, so a `#` comment
-- here still ran render-markdown's setup and then died on `#nil`, aborting
-- everything below (and md-render) at startup.
-- require("render-markdown").setup({})

-- md-render.nvim is loaded defensively: whatever its API is, a missing module
-- or a setup() that throws must not abort init.lua again. The failure is
-- reported natively (it now stays in :messages) instead of being swallowed.
local md_ok, md_render = pcall(require, "md-render")
if not md_ok then
	md_ok, md_render = pcall(require, "md_render")
end
if not md_ok then
	vim.notify("md-render.nvim is not loadable: " .. tostring(md_render), vim.log.levels.ERROR)
elseif type(md_render.setup) == "function" then
	local setup_ok, err = pcall(md_render.setup, {})
	if not setup_ok then
		vim.notify("md-render.nvim setup() failed: " .. tostring(err), vim.log.levels.ERROR)
	end
end
