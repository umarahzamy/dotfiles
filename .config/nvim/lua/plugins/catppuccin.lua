-- catppuccin/nvim (plugin, installed via vim.pack) instead of the built-in
-- nvim 0.12 colorscheme: gives the full theme engine (treesitter captures, LSP,
-- semantic tokens, plugin integrations) that runtime/colors/catppuccin.vim lacks.
--
-- transparent_background replaces the old manual "Normal bg=NONE" hack, and the
-- pinned pack revision predates nvim 0.12's PmenuBorder/PmenuKind groups, so they
-- are set here from the palette (matches the old blue completion border).
require("catppuccin").setup({
  flavour = "mocha",
  background = { light = "latte", dark = "mocha" },
  transparent_background = true,
  -- auto_integrations can't detect our pack names ("flash" vs "flash.nvim",
  -- "nvim-tree" vs "nvim-tree.lua"), so list the ones we actually run.
  integrations = {
    flash = true,
    grug_far = true,
    lsp_trouble = true,
    nvimtree = true,
    rainbow_delimiters = true,
    snacks = true,
  },
})

vim.api.nvim_create_autocmd("ColorScheme", {
  pattern = "catppuccin",
  callback = function()
    local C = require("catppuccin.palettes").get_palette("mocha")
    vim.api.nvim_set_hl(0, "PmenuBorder", { fg = C.blue, bg = "NONE" })
    vim.api.nvim_set_hl(0, "PmenuKind", { fg = C.blue, bg = "NONE" })
    vim.api.nvim_set_hl(0, "PmenuKindSel", { fg = C.blue, bg = C.surface0, bold = true })
  end,
})

vim.o.background = "dark" -- dark => mocha (latte on light)
vim.cmd.colorscheme("catppuccin")
