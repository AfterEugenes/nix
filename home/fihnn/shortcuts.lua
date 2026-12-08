-- snacks shortcuts

vim.keymap.set("n", "<leader>e", function()
	Snacks.explorer({ cwd = vim.fn.getcwd() })
end, { desc = "File explorer" })

vim.keymap.set("n", "<leader><space>", function()
	Snacks.picker.files()
end, { desc = "Find files" })

vim.keymap.set("n", "<leader>d", function()
	Snacks.dashboard.open()
end, { desc = "Open snacks dashboard" })

-- search shortcuts (snacks)

require("which-key").add({
	{ "<leader>s", group = "Search" },
})

vim.keymap.set("n", "<leader>sg", function()
	Snacks.picker.grep()
end, { desc = "Grep (root dir)" })

-- git shortcuts (mini.git)

require("which-key").add({
	{ "<leader>g", group = "Git" },
})

vim.keymap.set("n", "<leader>gs", "<cmd>Git status --short --branch<CR>", {
	desc = "Git status",
	silent = true,
})

vim.keymap.set("n", "<leader>gw", "<cmd>Git show<CR>", {
	desc = "Git status",
	silent = true,
})

vim.keymap.set("n", "<leader>gd", "<cmd>Git diff<CR>", {
	desc = "Git diff",
	silent = true,
})

vim.keymap.set("n", "<leader>ga", "<cmd>Git add %<CR>", {
	desc = "Git add file",
	silent = true,
})

vim.keymap.set("n", "<leader>gA", "<cmd>Git add -A<CR>", {
	desc = "Git add all changes",
	silent = true,
})

vim.keymap.set("n", "<leader>gc", "<cmd>Git commit<CR>", {
	desc = "Git commit",
	silent = true,
})

vim.keymap.set("n", "<leader>gp", "<cmd>Git push<CR>", {
	desc = "Git push",
	silent = true,
})

-- Find shortcuts (telescope)

local builtin = require("telescope.builtin")

require("which-key").add({
	{ "<leader>f", group = "Find" },
})

vim.keymap.set("n", "<leader>ff", builtin.find_files, {
	desc = "Find files",
	silent = true,
})

vim.keymap.set("n", "<leader>fg", builtin.live_grep, {
	desc = "Search in files",
	silent = true,
})

vim.keymap.set("n", "<leader>fb", builtin.buffers, {
	desc = "Find buffers",
	silent = true,
})

-- Markdown helpers: take a picture, save it next to your note and paste it as
-- a standard Markdown image, e.g. `![](assets/Picture_2026-12-07_23-55-12.png)`.
-- That is the format every renderer draws as an actual picture - md-render's
-- preview renders it automatically, and so do GitHub and the website - where
-- an Obsidian `![[wikilink]]` embed usually renders as just a link.
-- The PNG goes to <note folder>/<image dir>/<name>.png and the image link is
-- inserted at the cursor. Knobs (set before this file is sourced):

local image_dir = vim.g.md_image_dir or "assets"
local name_format = vim.g.md_name_format or "Picture_%s.png"
local link_format = vim.g.md_link_format or "![%s](%s)" -- alt text, path
local capture_cmd = vim.g.md_capture_cmd or { "flameshot", "gui", "-r" }

local function notify(msg, level)
	vim.notify(msg, level, { title = "markdown picture" })
end

-- run a command and return its raw stdout as bytes
local function run_capture(cmd)
	local chunks = {}
	local proc = vim.system(cmd, {
		stdout = function(_, data)
			if data then
				chunks[#chunks + 1] = data
			end
		end,
	}):wait()
	return table.concat(chunks), proc.code
end

-- directory where pictures are stored, created on demand
local function picture_dir()
	local dir = image_dir
	if not dir:match("^[/~]") then
		local file = vim.api.nvim_buf_get_name(0)
		local base = file ~= "" and vim.fn.fnamemodify(file, ":p:h") or vim.fn.getcwd()
		dir = base .. "/" .. dir
	end
	dir = vim.fn.fnamemodify(vim.fn.expand(dir), ":p")
	vim.fn.mkdir(dir, "p")
	return dir
end

-- unique filename based on the current timestamp
local function picture_name()
	local stamp = os.date("%Y-%m-%d_%H-%M-%S")
	local name = name_format:format(stamp)
	local n = 0
	while vim.fn.filereadable(picture_dir() .. "/" .. name) == 1 do
		n = n + 1
		name = name_format:format(stamp .. "_" .. n)
	end
	return name
end

local function insert_at_cursor(text)
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	vim.api.nvim_buf_set_text(0, row - 1, col, row - 1, col, { text })
	vim.api.nvim_win_set_cursor(0, { row, col + #text })
end

-- what the inserted link points at: the PNG is written to <image dir>/<name>,
-- so the link has to carry that path too - a bare filename (e.g.
-- `![[Picture.png]]`) resolves for neither a renderer nor the website
local function link_target(name)
	if image_dir:match("^[/~]") then
		return vim.fn.fnamemodify(vim.fn.expand(image_dir), ":p") .. "/" .. name
	end
	return (image_dir:gsub("/+$", "")) .. "/" .. name
end

-- save `data` (PNG bytes) and insert the Markdown image link at the cursor
local function save_and_insert(data)
	if data == "" then
		notify("no image captured, nothing inserted", vim.log.levels.WARN)
		return
	end
	if data:sub(1, 4) ~= "\137PNG" then
		notify("captured data is not a PNG, nothing inserted", vim.log.levels.ERROR)
		return
	end

	local dir = picture_dir()
	local name = picture_name()
	local path = dir .. "/" .. name

	local file = io.open(path, "wb")
	if not file then
		notify("cannot write " .. path, vim.log.levels.ERROR)
		return
	end
	file:write(data)
	file:close()

	insert_at_cursor(link_format:format(name, link_target(name)))
	notify("saved " .. path)
end

vim.api.nvim_create_autocmd("FileType", {
	pattern = "markdown",
	callback = function(args)
		require("which-key").add({
			{ "<leader>m", group = "markdown", icon = { cat = "filetype", name = "markdown" }, buffer = args.buf },
		})
		vim.keymap.set("n", "<leader>ms", function()
			save_and_insert(run_capture(capture_cmd))
		end, { buffer = args.buf, desc = "Screenshot (as ![](assets/Picture.png))" })

		vim.keymap.set("n", "<leader>mc", function()
			save_and_insert(run_capture({ "wl-paste", "--type", "image/png" }))
		end, { buffer = args.buf, desc = "Clipboard image (as ![](assets/Picture.png))" })

		-- md-render preview in a split on the left. `:MdRender split` shows the
		-- source and the render side by side and `topleft vert` puts the render
		-- at the far left; pressing the key again closes that split.
		vim.keymap.set("n", "<leader>mp", function()
			local src_name = vim.api.nvim_buf_get_name(0)
			for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
				local b = vim.api.nvim_win_get_buf(w)
				if
					vim.b[b].md_render -- a buffer md-render renders into
					and vim.api.nvim_win_get_config(w).relative == "" -- not a float
					and (src_name == "" or vim.api.nvim_buf_get_name(b) == src_name .. " [render]")
				then
					vim.api.nvim_win_close(w, true)
					return
				end
			end
			vim.cmd("topleft vert MdRender split")
		end, { desc = "markdown preview (split left, toggle)", buffer = args.buf, silent = true })
	end,
})
