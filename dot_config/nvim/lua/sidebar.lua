local M = {}

local active_view = "outline"
local tree_tab_visible = false
local tree_api

local function tree()
  tree_api = tree_api or require("nvim-tree.api").tree
  return tree_api
end

local function aerial()
  return require("aerial")
end

local function is_tree_open()
  return tree().is_visible()
end

local function is_outline_open()
  return aerial().is_open()
end

local function visible_view()
  local tree_open = is_tree_open()
  local outline_open = is_outline_open()

  if tree_open and outline_open then
    local ft = vim.bo[vim.api.nvim_get_current_buf()].filetype
    if ft == "NvimTree" then
      return "tree"
    elseif ft == "aerial" then
      return "outline"
    end
    return active_view
  elseif tree_open then
    return "tree"
  elseif outline_open then
    return "outline"
  end
end

local function sidebar_highlights()
  local focused = vim.api.nvim_get_hl(0, { name = "StatusLine", link = false })
  focused.fg = focused.fg or 0xcdd6f4
  focused.bg = "NONE"
  vim.api.nvim_set_hl(0, "NvimSidebarTabFocused", focused)

  local unfocused = vim.api.nvim_get_hl(0, { name = "StatusLineNC", link = false })
  unfocused.fg = unfocused.fg or 0x45475a
  unfocused.bg = "NONE"
  vim.api.nvim_set_hl(0, "NvimSidebarTabUnfocused", unfocused)
end

local function tabline()
  local outline_hl = active_view == "outline" and "NvimSidebarTabFocused" or "NvimSidebarTabUnfocused"
  local outline = string.format("%%#%s# %%@NvimSidebarSelectOutline@ Outline %%T", outline_hl)
  if not tree_tab_visible then
    return outline .. "%#TabLineFill#%T"
  end

  local tree_hl = active_view == "tree" and "NvimSidebarTabFocused" or "NvimSidebarTabUnfocused"
  return string.format(
    "%%#%s# %%@NvimSidebarSelectTree@ Tree %%T%s%%#TabLineFill#%%T",
    tree_hl,
    outline
  )
end

local function refresh_tabline()
  if is_tree_open() or is_outline_open() then
    vim.o.tabline = tabline()
    vim.o.showtabline = 2
  else
    vim.o.tabline = ""
    vim.o.showtabline = 0
  end
  vim.cmd.redrawtabline()
end

local function close_panels()
  if is_tree_open() then
    tree().close()
  end
  if is_outline_open() then
    aerial().close()
  end
end

local function editor_window()
  local current = vim.api.nvim_get_current_win()
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    local ft = vim.bo[buf].filetype
    local bt = vim.bo[buf].buftype
    local is_sidebar = ft == "NvimTree" or ft == "aerial"
    local is_panel = ft == "trouble" or ft == "panel-problems-empty" or ft == "panel-terminal-list" or bt == "terminal"
    if not is_sidebar and not is_panel and bt == "" then
      return win
    end
  end
  return current
end

function M.select(view, opts)
  assert(view == "tree" or view == "outline", "sidebar view must be 'tree' or 'outline'")
  active_view = view
  tree_tab_visible = view == "tree"
  refresh_tabline()

  if view == "tree" then
    if is_outline_open() then
      aerial().close()
    end
    tree().open(opts)
  else
    if is_tree_open() then
      tree().close()
    end
    vim.api.nvim_set_current_win(editor_window())
    aerial().open(vim.tbl_extend("force", opts or {}, {
      direction = "left",
      focus = true,
    }))
  end

  refresh_tabline()
  local ok, panel = pcall(require, "panel")
  if ok then
    panel.refresh_layout()
  end
end

function M.toggle()
  local shown = visible_view()
  if shown then
    active_view = shown
    close_panels()
    refresh_tabline()
  else
    M.select(active_view)
  end
end

function M.close()
  local shown = visible_view()
  if shown then
    active_view = shown
  end
  close_panels()
  refresh_tabline()
  local ok, panel = pcall(require, "panel")
  if ok then
    panel.refresh_layout()
  end
end

function M.setup()
  sidebar_highlights()
  vim.cmd([[
    function! NvimSidebarSelectTree(minwid, clicks, button, mods) abort
      lua require("sidebar").select("tree")
    endfunction
    function! NvimSidebarSelectOutline(minwid, clicks, button, mods) abort
      lua require("sidebar").select("outline")
    endfunction
  ]])

  -- Show the selector only while a sidebar view is open.
  refresh_tabline()
  local group = vim.api.nvim_create_augroup("NvimSidebarTabs", { clear = true })
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = function()
      sidebar_highlights()
      refresh_tabline()
    end,
  })
  vim.api.nvim_create_autocmd({ "WinEnter", "WinClosed", "BufWinEnter" }, {
    group = group,
    callback = function()
      vim.schedule(refresh_tabline)
    end,
  })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = { "NvimTree", "aerial" },
    callback = function(ev)
      vim.keymap.set("n", "<C-j>", function()
        M.close()
        require("panel").toggle()
      end, { buffer = ev.buf, desc = "panel: toggle from sidebar" })
    end,
  })

  vim.api.nvim_create_user_command("SidebarToggle", M.toggle, { desc = "Toggle sidebar, keeping selected view" })
  vim.api.nvim_create_user_command("SidebarTree", function()
    M.select("tree")
  end, { desc = "Show sidebar Explorer" })
  vim.api.nvim_create_user_command("SidebarOutline", function()
    M.select("outline")
  end, { desc = "Show sidebar Outline" })
end

return M
