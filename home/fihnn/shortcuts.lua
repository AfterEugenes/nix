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

vim.keymap.set("n", "<leader>gd", "<cmd>Git diff<CR>", {
	desc = "Git diff",
	silent = true,
})

vim.keymap.set("n", "<leader>gac", "<cmd>Git add %<CR>", {
	desc = "Git ",
	silent = true,
})

vim.keymap.set("n", "<leader>gaa", "<cmd>Git add -A<CR>", {
	desc = "Git add all changes",
	silent = true,
})
