local M = {}

local active_view = "terminal"
local problems_tab_visible = false
local maximized = false
local normal_heights = {}
local terminal_buffers = {}
local active_terminal_buf
local terminal_list_buf
local empty_problems_buf

local function trouble()
  return require("trouble")
end

local function sync_terminal_buffers()
  local ordered, seen = {}, {}
  for _, buf in ipairs(terminal_buffers) do
    if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "terminal" and not seen[buf] then
      ordered[#ordered + 1] = buf
      seen[buf] = true
    end
  end
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "terminal" and not seen[buf] then
      ordered[#ordered + 1] = buf
      seen[buf] = true
    end
  end
  terminal_buffers = ordered

  if not active_terminal_buf or not seen[active_terminal_buf] then
    active_terminal_buf = nil
    for _, buf in ipairs(terminal_buffers) do
      local job = vim.b[buf].terminal_job_id
      if job then
        local ok, status = pcall(vim.fn.jobwait, { job }, 0)
        if ok and status[1] == -1 then
          active_terminal_buf = buf
          break
        end
      end
    end
  end
end

local function remember_terminal(buf)
  if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "terminal" then
    vim.b[buf].panel_terminal_session = true
    vim.bo[buf].buflisted = false
    vim.bo[buf].bufhidden = "hide"
  end
  sync_terminal_buffers()
  if not vim.tbl_contains(terminal_buffers, buf) then
    terminal_buffers[#terminal_buffers + 1] = buf
  end
  active_terminal_buf = buf
end

local function terminal_window()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.bo[vim.api.nvim_win_get_buf(win)].buftype == "terminal" then
      return win
    end
  end
end

local function terminal_list_window()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "panel-terminal-list" then
      return win
    end
  end
end

local function terminal_panel_open()
  return terminal_window() ~= nil or terminal_list_window() ~= nil
end

local function terminal_running(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "terminal" then
    return false
  end
  local job = vim.b[buf].terminal_job_id
  if not job then
    return false
  end
  local ok, status = pcall(vim.fn.jobwait, { job }, 0)
  return ok and status[1] == -1
end

local function live_terminal_buffers()
  sync_terminal_buffers()
  local live = {}
  for _, buf in ipairs(terminal_buffers) do
    if terminal_running(buf) then
      live[#live + 1] = buf
    end
  end
  return live
end

local function problems_window()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local ft = vim.bo[vim.api.nvim_win_get_buf(win)].filetype
    if ft == "trouble" or ft == "panel-problems-empty" then
      return win
    end
  end
end

local function empty_problems_window()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "panel-problems-empty" then
      return win
    end
  end
end

local function problems_open()
  return trouble().is_open("diagnostics") or problems_window() ~= nil
end

local function has_diagnostics()
  return #vim.diagnostic.get() > 0
end

local function visible_view()
  local terminal_open = terminal_panel_open()
  local problems = problems_open()
  if terminal_open and problems then
    local ft = vim.bo[vim.api.nvim_get_current_buf()].filetype
    return (ft == "trouble" or ft == "panel-problems-empty") and "problems" or "terminal"
  elseif terminal_open then
    return "terminal"
  elseif problems then
    return "problems"
  end
end

local function panel_highlights()
  local focused = vim.api.nvim_get_hl(0, { name = "StatusLine", link = false })
  focused.fg = focused.fg or 0xcdd6f4
  focused.bg = "NONE"
  vim.api.nvim_set_hl(0, "NvimPanelTabFocused", focused)
  vim.api.nvim_set_hl(0, "NvimPanelButton", focused)

  local unfocused = vim.api.nvim_get_hl(0, { name = "StatusLineNC", link = false })
  unfocused.fg = unfocused.fg or 0x45475a
  unfocused.bg = "NONE"
  vim.api.nvim_set_hl(0, "NvimPanelTabUnfocused", unfocused)
end

local function size_button()
  local action = maximized and "Min" or "Max"
  return string.format("%%=%%#NvimPanelButton# %%@NvimPanelToggleSize@ %s %%T%%#WinBar#", action)
end

local function tabbar(include_size)
  local terminal_hl = active_view == "terminal" and "NvimPanelTabFocused" or "NvimPanelTabUnfocused"
  local terminal = string.format("%%#%s# %%@NvimPanelSelectTerminal@ Terminal %%T%%#WinBar#", terminal_hl)
  local tabs = terminal
  if problems_tab_visible then
    local problems_hl = active_view == "problems" and "NvimPanelTabFocused" or "NvimPanelTabUnfocused"
    tabs = string.format("%%#%s# %%@NvimPanelSelectProblems@ Problems %%T%%#WinBar#%s", problems_hl, terminal)
  end
  return include_size == false and tabs or (tabs .. size_button())
end

local function clear_stale_panel_highlight(win)
  local current = vim.wo[win].winhighlight
  local kept = {}
  for _, mapping in ipairs(vim.split(current, ",", { trimempty = true })) do
    local _, target = mapping:match("^([^:]+):(.+)$")
    if target ~= "NvimPanelBackground" then
      kept[#kept + 1] = mapping
    end
  end
  vim.wo[win].winhighlight = table.concat(kept, ",")
end

local function set_tabbar(win)
  if not vim.api.nvim_win_is_valid(win) then
    return
  end
  clear_stale_panel_highlight(win)
  local buf = vim.api.nvim_win_get_buf(win)
  local ft = vim.bo[buf].filetype
  if ft == "panel-terminal-list" then
    vim.wo[win].number = false
    vim.wo[win].relativenumber = false
    vim.wo[win].signcolumn = "no"
    vim.wo[win].foldcolumn = "0"
    vim.wo[win].statuscolumn = ""
    vim.api.nvim_set_option_value("winbar", size_button(), { win = win })
    vim.wo[win].statusline = " "
  elseif vim.bo[buf].buftype == "terminal" then
    vim.api.nvim_set_option_value("winbar", tabbar(terminal_list_window() == nil), { win = win })
  elseif ft == "trouble" or ft == "panel-problems-empty" then
    vim.api.nvim_set_option_value("winbar", tabbar(true), { win = win })
  end
end

local function refresh_tabbars()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    set_tabbar(win)
  end
end

local function setup_terminal_list_buffer()
  if terminal_list_buf and vim.api.nvim_buf_is_valid(terminal_list_buf) then
    return terminal_list_buf
  end

  terminal_list_buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(terminal_list_buf, "Terminal List")
  vim.bo[terminal_list_buf].buftype = "nofile"
  vim.bo[terminal_list_buf].bufhidden = "hide"
  vim.bo[terminal_list_buf].swapfile = false
  vim.bo[terminal_list_buf].buflisted = false
  vim.bo[terminal_list_buf].modifiable = false
  vim.bo[terminal_list_buf].filetype = "panel-terminal-list"

  local opts = { buffer = terminal_list_buf, desc = "terminal sessions" }
  vim.keymap.set("n", "<CR>", function()
    M.activate_terminal(vim.api.nvim_win_get_cursor(0)[1])
  end, opts)
  vim.keymap.set("n", "<2-LeftMouse>", function()
    local mouse = vim.fn.getmousepos()
    M.activate_terminal(mouse.line)
  end, opts)
  vim.keymap.set("n", "<LeftMouse>", function()
    local mouse = vim.fn.getmousepos()
    M.activate_terminal(mouse.line)
  end, opts)
  vim.keymap.set("n", "j", function()
    M.cycle_terminal(1)
  end, opts)
  vim.keymap.set("n", "k", function()
    M.cycle_terminal(-1)
  end, opts)
  vim.keymap.set("n", "a", M.new_terminal, opts)

  return terminal_list_buf
end

local function resize_terminal_list()
  local list_win = terminal_list_window()
  local term_win = terminal_window()
  if not list_win or not term_win then
    return
  end
  local available = vim.api.nvim_win_get_width(list_win) + vim.api.nvim_win_get_width(term_win)
  local width = math.max(12, math.floor(available * 0.1))
  if vim.api.nvim_win_get_width(list_win) ~= width then
    pcall(vim.api.nvim_win_set_width, list_win, width)
  end
end

local function schedule_resize_terminal_list()
  vim.defer_fn(resize_terminal_list, 20)
end

local function terminal_title(buf)
  local title = vim.b[buf].term_title
  if not title or title == "" then
    local info
    local job = vim.b[buf].terminal_job_id
    if job then
      local ok, result = pcall(vim.api.nvim_get_chan_info, job)
      if ok then
        info = result
      end
    end
    title = info and info.argv and info.argv[1] or "Terminal"
  elseif title:match("^term://") then
    title = title:match(":([^:]*)$") or title
  end
  return title:gsub("^.*/", "")
end

local function short_terminal_title(buf)
  local title = terminal_title(buf)
  local prefix, process = title:match("^(.-)%s+::%s+(.+)$")
  if process then
    title = prefix == "ssh" and "ssh" or process
  end
  return title:gsub("^.*/", "")
end

-- Default mode shows the foreground PTY process. Set
-- vim.g.panel_terminal_name_mode = "title" to show the terminal's full title instead.
local function render_terminal_list()
  sync_terminal_buffers()
  local buf = setup_terminal_list_buffer()
  local lines = {}
  local sessions = live_terminal_buffers()
  local title_mode = vim.g.panel_terminal_name_mode == "title"
  for i, term_buf in ipairs(sessions) do
    local title
    if title_mode then
      title = terminal_title(term_buf)
    else
      title = vim.b[term_buf].panel_process_name or short_terminal_title(term_buf)
    end
    lines[i] = title or ("Terminal " .. i)
  end
  if #lines == 0 then
    lines[1] = "No terminals"
  end

  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false

  local win = terminal_list_window()
  if win then
    local index
    for i, term_buf in ipairs(sessions) do
      if term_buf == active_terminal_buf then
        index = i
        break
      end
    end
    if index then
      pcall(vim.api.nvim_win_set_cursor, win, { index, 0 })
    end
    set_tabbar(win)
  end
end

local function ensure_terminal_list_window(term_win)
  local sessions = live_terminal_buffers()
  if #sessions <= 1 then
    local list_win = terminal_list_window()
    if list_win then
      vim.api.nvim_win_hide(list_win)
    end
    return nil
  end

  local win = terminal_list_window()
  if not win then
    local buf = setup_terminal_list_buffer()
    local width = math.max(12, math.floor(vim.api.nvim_win_get_width(term_win) * 0.1))
    vim.api.nvim_set_current_win(term_win)
    vim.cmd("rightbelow vsplit")
    win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(win, buf)
    vim.api.nvim_win_set_width(win, width)
    vim.wo[win].winfixwidth = false
    vim.wo[win].statusline = " "
  end
  resize_terminal_list()
  render_terminal_list()
  return win
end

local process_timer

local function poll_terminal_process(buf)
  if vim.g.panel_terminal_name_mode == "title" or not terminal_running(buf) then
    return
  end
  local job = vim.b[buf].terminal_job_id
  if not job then
    return
  end
  local ok, info = pcall(vim.api.nvim_get_chan_info, job)
  if not ok or not info.pty then
    return
  end

  local tty = info.pty:gsub("^/dev/", "")
  vim.system({
    "ps",
    "-t",
    tty,
    "--sort=pid",
    "-o",
    "tpgid=,pgid=,pid=,stat=,comm=",
  }, { text = true }, function(result)
    if result.code ~= 0 then
      return
    end
    local foreground
    for _, line in ipairs(vim.split(result.stdout, "\n", { trimempty = true })) do
      local tpgid, pgid, _, state, command =
        line:match("^%s*(%d+)%s+(%d+)%s+(%d+)%s+(%S+)%s+(.+)$")
      if tpgid and tpgid == pgid and not state:find("Z", 1, true) then
        foreground = command:gsub("^%s+", ""):gsub("%s+$", "")
      end
    end
    if foreground and foreground ~= "" then
      vim.schedule(function()
        if vim.api.nvim_buf_is_valid(buf) and vim.b[buf].panel_process_name ~= foreground then
          vim.b[buf].panel_process_name = foreground
          if terminal_list_window() then
            render_terminal_list()
          end
        end
      end)
    end
  end)
end

local function stop_process_polling()
  if process_timer then
    process_timer:stop()
    process_timer:close()
    process_timer = nil
  end
end

local function start_process_polling()
  if process_timer then
    return
  end
  process_timer = vim.uv.new_timer()
  -- Poll foreground jobs frequently without excessive per-session ps overhead.
  local interval = tonumber(vim.g.panel_terminal_process_poll_ms) or 100
  interval = math.max(100, interval)
  process_timer:start(50, interval, vim.schedule_wrap(function()
    if not terminal_panel_open() then
      stop_process_polling()
      return
    end
    if vim.g.panel_terminal_name_mode ~= "title" then
      sync_terminal_buffers()
      for _, buf in ipairs(terminal_buffers) do
        poll_terminal_process(buf)
      end
    end
  end))
end

local function maximize_window(win)
  if vim.api.nvim_win_is_valid(win) then
    vim.api.nvim_set_current_win(win)
    vim.cmd("wincmd _")
  end
end

local function apply_panel_size(view, win)
  if not vim.api.nvim_win_is_valid(win) then
    return
  end
  if maximized then
    maximize_window(win)
  else
    normal_heights[view] = normal_heights[view] or vim.api.nvim_win_get_height(win)
  end
  set_tabbar(win)
end

local function hide_terminal()
  local list_win = terminal_list_window()
  if list_win then
    vim.api.nvim_win_hide(list_win)
  end
  local win = terminal_window()
  if win then
    vim.api.nvim_win_hide(win)
  end
  stop_process_polling()
end

local function close_problems()
  if trouble().is_open("diagnostics") then
    trouble().close("diagnostics")
  end
  local win = empty_problems_window()
  if win then
    vim.api.nvim_win_hide(win)
  end
end

local function close_bottom()
  close_problems()
  hide_terminal()
end

local function focus_terminal(win)
  vim.api.nvim_set_current_win(win)
  vim.schedule(function()
    if vim.api.nvim_win_is_valid(win) and vim.api.nvim_get_current_win() == win then
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.bo[buf].buftype == "terminal" and terminal_running(buf) then
        vim.cmd.startinsert()
      end
    end
  end)
end

local function show_empty_problems()
  local win = empty_problems_window()
  if win then
    apply_panel_size("problems", win)
    vim.api.nvim_set_current_win(win)
    return
  end

  if not empty_problems_buf or not vim.api.nvim_buf_is_valid(empty_problems_buf) then
    empty_problems_buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_name(empty_problems_buf, "Problems")
    vim.bo[empty_problems_buf].buftype = "nofile"
    vim.bo[empty_problems_buf].bufhidden = "hide"
    vim.bo[empty_problems_buf].swapfile = false
    vim.bo[empty_problems_buf].buflisted = false
    vim.bo[empty_problems_buf].modifiable = false
    vim.bo[empty_problems_buf].filetype = "panel-problems-empty"
  end

  local base_height = vim.api.nvim_win_get_height(0)
  vim.cmd("botright split")
  win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(win, empty_problems_buf)
  local height = math.max(5, math.floor(base_height * 0.4))
  vim.api.nvim_win_set_height(win, height)
  normal_heights.problems = normal_heights.problems or height
  apply_panel_size("problems", win)
end

local function show_terminal()
  sync_terminal_buffers()
  local win = terminal_window()
  if not win then
    local orphan_list = terminal_list_window()
    if orphan_list then
      vim.api.nvim_win_hide(orphan_list)
    end
    local base_height = vim.api.nvim_win_get_height(0)
    vim.cmd("botright split")
    win = vim.api.nvim_get_current_win()

    if active_terminal_buf and vim.api.nvim_buf_is_valid(active_terminal_buf) then
      vim.api.nvim_win_set_buf(win, active_terminal_buf)
    else
      -- Use Neovim's default shell and terminal settings.
      vim.cmd("terminal")
      remember_terminal(vim.api.nvim_get_current_buf())
    end

    local height = math.max(5, math.floor(base_height * 0.4))
    vim.api.nvim_win_set_height(win, height)
    normal_heights.terminal = normal_heights.terminal or height
  elseif active_terminal_buf and vim.api.nvim_win_get_buf(win) ~= active_terminal_buf then
    vim.api.nvim_win_set_buf(win, active_terminal_buf)
  end

  ensure_terminal_list_window(win)
  render_terminal_list()
  apply_panel_size("terminal", win)
  start_process_polling()
  focus_terminal(win)
end

function M.select(view)
  assert(view == "problems" or view == "terminal", "panel view must be 'problems' or 'terminal'")
  active_view = view
  problems_tab_visible = view == "problems"

  if view == "problems" then
    hide_terminal()
    local win = problems_window()
    local win_ft = win and vim.bo[vim.api.nvim_win_get_buf(win)].filetype
    if trouble().is_open("diagnostics") and win_ft == "trouble" then
      apply_panel_size("problems", win)
      vim.api.nvim_set_current_win(win)
      return
    end
    if not has_diagnostics() then
      if trouble().is_open("diagnostics") then
        trouble().close("diagnostics")
      end
      show_empty_problems()
      return
    end
    if win_ft == "panel-problems-empty" then
      vim.api.nvim_win_hide(win)
    end
    trouble().open({ mode = "diagnostics" })
    vim.schedule(function()
      local trouble_win = problems_window()
      if trouble_win and vim.bo[vim.api.nvim_win_get_buf(trouble_win)].filetype == "trouble" then
        apply_panel_size("problems", trouble_win)
      end
    end)
  else
    close_problems()
    show_terminal()
  end

  refresh_tabbars()
end

function M.activate_terminal(index)
  local sessions = live_terminal_buffers()
  local buf = sessions[index]
  if not buf then
    return
  end
  active_terminal_buf = buf

  local win = terminal_window()
  if not win then
    M.select("terminal")
    win = terminal_window()
  end
  if not win then
    return
  end

  if vim.api.nvim_win_get_buf(win) ~= buf then
    vim.api.nvim_win_set_buf(win, buf)
  end
  ensure_terminal_list_window(win)
  render_terminal_list()
  apply_panel_size("terminal", win)
  focus_terminal(win)
end

function M.on_terminal_close(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  vim.b[buf].panel_terminal_exited = true
  sync_terminal_buffers()
  render_terminal_list()

  local win = terminal_window()
  local displayed = win and vim.api.nvim_win_get_buf(win) == buf
  local live = live_terminal_buffers()
  local available = {}
  for _, session in ipairs(live) do
    if session ~= buf then
      available[#available + 1] = session
    end
  end

  local closed_index = 1
  for i, session in ipairs(terminal_buffers) do
    if session == buf then
      closed_index = i
      break
    end
  end
  local next_session
  for offset = 1, #terminal_buffers do
    local index = ((closed_index - 1 - offset) % #terminal_buffers) + 1
    local candidate = terminal_buffers[index]
    if candidate ~= buf and terminal_running(candidate) then
      next_session = candidate
      break
    end
  end
  next_session = next_session or available[1]

  if #available == 0 then
    -- Retain the exited buffer, but close the panel rather than leave an
    -- unusable "[Process exited]" terminal focused.
    active_terminal_buf = nil
    if win then
      hide_terminal()
    end
    render_terminal_list()
    return
  end

  if not displayed then
    if active_terminal_buf == buf then
      active_terminal_buf = next_session
    end
    if win then
      ensure_terminal_list_window(win)
      refresh_tabbars()
    end
    render_terminal_list()
    return
  end

  for i, session in ipairs(live) do
    if session == next_session then
      M.activate_terminal(i)
      return
    end
  end
end

function M.cycle_terminal(step)
  local sessions = live_terminal_buffers()
  if #sessions == 0 then
    if #terminal_buffers == 0 then
      M.select("terminal")
    end
    return
  end

  local index = 1
  for i, buf in ipairs(sessions) do
    if buf == active_terminal_buf then
      index = i
      break
    end
  end
  index = ((index - 1 + step) % #sessions) + 1
  M.activate_terminal(index)
end

function M.cycle_buffer(step)
  local buffers = {}
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buflisted and vim.bo[buf].buftype ~= "terminal" then
      buffers[#buffers + 1] = buf
    end
  end
  if #buffers == 0 then
    return
  end

  local current = vim.api.nvim_get_current_buf()
  local index
  for i, buf in ipairs(buffers) do
    if buf == current then
      index = i
      break
    end
  end
  if index then
    index = ((index - 1 + step) % #buffers) + 1
  else
    index = step > 0 and 1 or #buffers
  end
  local target = buffers[index]
  if target ~= current then
    vim.cmd("buffer! " .. target)
  end
end

function M.new_terminal()
  sync_terminal_buffers()
  local prior_count = #terminal_buffers
  local win = terminal_window()
  if not win then
    M.select("terminal")
    win = terminal_window()
    if not win or prior_count == 0 then
      return
    end
  end

  active_view = "terminal"
  problems_tab_visible = false
  close_problems()
  win = terminal_window() or win
  vim.api.nvim_set_current_win(win)
  -- Run the user's default shell in a fresh native terminal buffer.
  vim.cmd("terminal")
  remember_terminal(vim.api.nvim_get_current_buf())
  ensure_terminal_list_window(win)
  render_terminal_list()
  apply_panel_size("terminal", win)
  start_process_polling()
  refresh_tabbars()
  focus_terminal(win)
end

function M.toggle()
  local shown = visible_view()
  if shown then
    active_view = shown
    close_bottom()
  else
    M.select(active_view)
  end
end

function M.close()
  local shown = visible_view()
  if shown then
    active_view = shown
  end
  close_bottom()
end

function M.refresh_layout()
  schedule_resize_terminal_list()
end

function M.toggle_maximize()
  local view = visible_view()
  if not view then
    return
  end

  local win
  if view == "terminal" then
    win = terminal_window()
  else
    win = problems_window()
  end
  if not win then
    return
  end

  if maximized then
    maximized = false
    local height = normal_heights[view]
    if height then
      vim.api.nvim_win_set_height(win, height)
    end
  else
    normal_heights[view] = vim.api.nvim_win_get_height(win)
    maximized = true
    maximize_window(win)
  end
  refresh_tabbars()
  if view == "terminal" then
    focus_terminal(win)
  end
end

function M.setup()
  panel_highlights()

  -- Neovim normally wipes a successful default-shell terminal on exit.
  -- Panel sessions keep the buffer for scrollback; the init TermClose handler
  -- still deletes non-panel terminal buffers.
  for _, autocmd in ipairs(vim.api.nvim_get_autocmds({ group = "nvim.terminal", event = "TermClose" })) do
    if autocmd.desc and autocmd.desc:find("Automatically close terminal buffers", 1, true) then
      vim.api.nvim_del_autocmd(autocmd.id)
    end
  end

  vim.cmd([[
    function! NvimPanelSelectProblems(minwid, clicks, button, mods) abort
      lua require("panel").select("problems")
    endfunction
    function! NvimPanelSelectTerminal(minwid, clicks, button, mods) abort
      lua require("panel").select("terminal")
    endfunction
    function! NvimPanelToggleSize(minwid, clicks, button, mods) abort
      lua require("panel").toggle_maximize()
    endfunction
  ]])

  local group = vim.api.nvim_create_augroup("NvimBottomPanelTabs", { clear = true })
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = function()
      panel_highlights()
      refresh_tabbars()
    end,
  })
  vim.api.nvim_create_autocmd({ "BufWinEnter", "WinEnter" }, {
    group = group,
    callback = function(ev)
      local win = ev.event == "WinEnter" and vim.api.nvim_get_current_win() or vim.fn.bufwinid(ev.buf)
      if win and win > 0 then
        set_tabbar(win)
      end
      schedule_resize_terminal_list()
    end,
  })
  vim.api.nvim_create_autocmd({ "WinResized", "VimResized" }, {
    group = group,
    callback = schedule_resize_terminal_list,
  })
  vim.api.nvim_create_autocmd("DiagnosticChanged", {
    group = group,
    callback = function()
      if empty_problems_window() and has_diagnostics() then
        vim.schedule(function()
          M.select("problems")
        end)
      end
    end,
  })

  vim.api.nvim_create_user_command("PanelToggle", M.toggle, { desc = "Toggle bottom panel, keeping selected view" })
  vim.api.nvim_create_user_command("PanelProblems", function()
    M.select("problems")
  end, { desc = "Show Problems panel" })
  vim.api.nvim_create_user_command("PanelTerminal", function()
    M.select("terminal")
  end, { desc = "Show Terminal panel" })
  vim.api.nvim_create_user_command("PanelNewTerminal", M.new_terminal, { desc = "Create a new terminal session" })

  vim.api.nvim_create_autocmd("TermOpen", {
    group = group,
    callback = function(ev)
      local opts = { buffer = ev.buf, desc = "terminal sessions" }
      vim.keymap.set("n", "<C-S-t>", M.new_terminal, opts)
      vim.keymap.set("n", "<C-Tab>", function()
        M.cycle_terminal(1)
      end, opts)
      vim.keymap.set("n", "<C-S-Tab>", function()
        M.cycle_terminal(-1)
      end, opts)
    end,
  })

  vim.keymap.set("t", "<C-S-t>", M.new_terminal, { desc = "terminal: new session" })
  vim.keymap.set("t", "<C-Tab>", function()
    M.cycle_terminal(1)
  end, { desc = "terminal: next session" })
  vim.keymap.set("t", "<C-S-Tab>", function()
    M.cycle_terminal(-1)
  end, { desc = "terminal: previous session" })
  vim.keymap.set("t", "<C-j>", function()
    require("sidebar").close()
    M.toggle()
  end, { desc = "panel: close current view from Terminal" })

  vim.api.nvim_create_autocmd("TermRequest", {
    group = group,
    callback = function(ev)
      local sequence = ev.data and ev.data.sequence or ""
      local title_changed = sequence:find("\27]0;", 1, true)
        or sequence:find("\27]1;", 1, true)
        or sequence:find("\27]2;", 1, true)
      if title_changed then
        vim.b[ev.buf].panel_process_name = nil
        if terminal_list_window() then
          vim.schedule(render_terminal_list)
        end
      end
    end,
  })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = stop_process_polling,
  })
  vim.api.nvim_create_autocmd("TermClose", {
    group = group,
    callback = function(ev)
      vim.schedule(function()
        M.on_terminal_close(ev.buf)
      end)
    end,
  })

  refresh_tabbars()
end

return M
