vim.keymap.set("n", "<leader>e", function()
	Snacks.explorer({ cwd = vim.fn.getcwd() })
end, { desc = "File explorer" })

vim.keymap.set("n", "<leader><space>", function()
	Snacks.picker.files()
end, { desc = "Find files" })

vim.keymap.set("n", "<leader>m", function()
	Snacks.dashboard.open()
end, { desc = "Open main menu" })

-- git shortcuts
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
