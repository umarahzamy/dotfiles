require("aerial").setup({
  backends = {
    [""] = {},
    _ = { "treesitter", "lsp", "markdown", "asciidoc", "man" },
  },
  layout = {
    default_direction = "left",
    placement = "edge",
    width = 40,
    min_width = 40,
    max_width = 40,
    resize_to_content = false,
  },
  attach_mode = "global",
  autojump = true,
  show_guides = true,
})
