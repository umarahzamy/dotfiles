pcall(function()
  require("trouble").setup({
    focus = true,
    win = {
      type = "split",
      position = "bottom",
      size = 0.4,
    },
    keys = {
      ["h"] = "fold_close",
      ["l"] = "fold_open",
    },
  })

  local panel = require("panel")
  panel.setup()

  local function show_problems()
    panel.select("problems")
  end
  vim.keymap.set("n", "<C-S-m>", show_problems, { desc = "panel: show Problems" })
  vim.keymap.set("t", "<C-S-m>", show_problems, { desc = "panel: show Problems" })

  vim.keymap.set("n", "<C-j>", function()
    require("sidebar").close()
    panel.toggle()
  end, { desc = "panel: toggle current view" })
end)
