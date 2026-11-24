-- vim-fugitive – Git porcelain inside Neovim, Magit-inspired

pcall(function()
  vim.keymap.set("n", "<leader>gs", ":Git<CR>", { desc = "fugitive: git status" })
end)
