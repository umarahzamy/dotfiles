vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

if vim.fn.has("win32") == 1 then
	vim.opt.shell = "pwsh"
	vim.opt.shellcmdflag = table.concat({
		"-NoLogo -NoProfile -ExecutionPolicy RemoteSigned -Command",
		"[Console]::InputEncoding=[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new();",
		"$PSDefaultParameterValues['Out-File:Encoding']='utf8';",
		"$PSStyle.OutputRendering = 'PlainText';",
	}, " ")
	vim.opt.shellpipe = "> %s 2>&1"
	vim.opt.shellquote = ""
	vim.opt.shellxquote = ""
	vim.opt.shelltemp = false
	vim.g.__SuppressAnsiEscapeSequences = 1
end

vim.opt.autoread = true
vim.opt.breakindent = true
vim.opt.clipboard = "unnamedplus"
vim.opt.cursorline = true
vim.opt.expandtab = true
vim.opt.ignorecase = true
vim.opt.incsearch = true
vim.opt.linebreak = true
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.shiftwidth = 2
vim.opt.smartcase = true
vim.opt.smartindent = true
vim.opt.softtabstop = 2
vim.opt.tabstop = 2
vim.opt.termguicolors = true
vim.opt.timeout = true
vim.opt.timeoutlen = 4000
vim.opt.undofile = true
vim.opt.updatetime = 250
vim.opt.wrap = true

-- autoread
local checktime_group = vim.api.nvim_create_augroup("auto_checktime", { clear = true })
vim.api.nvim_create_autocmd({ "WinEnter", "BufEnter", "FocusGained" }, {
	group = checktime_group,
	callback = function()
		if vim.bo.buftype ~= "nofile" then
			vim.cmd.checktime()
		end
	end,
})

vim.keymap.set({ "n", "v", "o" }, "q", "<Nop>")

-- : command-line completion menu navigation
vim.keymap.set("c", "<A-j>", "<C-n>", { desc = "command line: next suggestion" })
vim.keymap.set("c", "<A-k>", "<C-p>", { desc = "command line: previous suggestion" })

-- packages
vim.pack.add({
	{ src = "https://github.com/catppuccin/nvim", name = "catppuccin" },
	{ src = "https://github.com/tpope/vim-fugitive", name = "fugitive" },
	{ src = "https://github.com/dmtrKovalenko/fff.nvim", name = "fff" },
	{ src = "https://github.com/folke/flash.nvim", name = "flash" },
	{ src = "https://github.com/MagicDuck/grug-far.nvim", name = "grug-far" },
	{ src = "https://github.com/neovim/nvim-lspconfig", name = "lspconfig" },
	{ src = "https://github.com/nvim-treesitter/nvim-treesitter", name = "nvim-treesitter" },
	{ src = "https://github.com/HiPhish/rainbow-delimiters.nvim", name = "rainbow-delimiters.nvim" },
	{ src = "https://github.com/stevearc/aerial.nvim", name = "aerial" },
	{ src = "https://github.com/nvim-tree/nvim-web-devicons", name = "web-devicons" },
	{ src = "https://github.com/nvim-tree/nvim-tree.lua", name = "nvim-tree" },
	{ src = "https://github.com/folke/snacks.nvim", name = "snacks" },
	{ src = "https://github.com/folke/trouble.nvim", name = "trouble" },
})

-- fff: download binary on install/update
vim.api.nvim_create_autocmd("PackChanged", {
	callback = function(ev)
		local name, kind = ev.data.spec.name, ev.data.kind
		if name == "fff" and (kind == "install" or kind == "update") then
			if not ev.data.active then
				vim.cmd.packadd("fff.nvim")
			end
			require("fff.download").download_or_build_binary()
		end
	end,
})

-- global plugins: work in vscode also
-- theme toggle: comment the require below and uncomment default's to switch
require("plugins.catppuccin")
-- require("plugins.default")
require("plugins.flash")
require("plugins.typst")
require("plugins.vscode")

-- non-vscode: plugins, keymaps, UI
if not vim.g.vscode then
	vim.opt.mouse = "a"

	-- buffer cycling skips terminal and other unlisted buffers
	vim.keymap.set("n", "[b", function()
		require("panel").cycle_buffer(-1)
	end, { desc = "buffer: previous listed non-terminal" })
	vim.keymap.set("n", "]b", function()
		require("panel").cycle_buffer(1)
	end, { desc = "buffer: next listed non-terminal" })

	-- terminal keymaps
	vim.keymap.set("t", "<C-Space>", "<C-\\><C-n>", { desc = "exit terminal (ctrl-space)" })
	vim.keymap.set("t", "[b", function()
		require("panel").cycle_buffer(-1)
	end, { desc = "buffer: previous listed non-terminal" })
	vim.keymap.set("t", "]b", function()
		require("panel").cycle_buffer(1)
	end, { desc = "buffer: next listed non-terminal" })
	-- vim.keymap.set("t", "<C-[>", "<C-\\><C-n>", { desc = "exit terminal (esc)" })
	for _, dir in ipairs({ "h", "j", "k", "l" }) do
		vim.keymap.set("t", "<C-w>" .. dir, ("<C-\\><C-n><C-w>%s"):format(dir), { desc = "terminal: move " .. dir })
	end
	vim.keymap.set({ "n", "t" }, "<C-`>", function()
		require("panel").select("terminal")
	end, { desc = "panel: show Terminal" })

	-- Keep panel sessions for scrollback; delete unrelated terminal buffers on exit.
	vim.api.nvim_create_autocmd("TermClose", {
		callback = function(ev)
			if vim.api.nvim_buf_is_valid(ev.buf) and not vim.b[ev.buf].panel_terminal_session then
				require("plugins.snacks").bufdelete(ev.buf)
			end
		end,
		desc = "retain panel terminal buffers; delete other exited terminals",
	})

	-- Enter terminal mode only when the terminal job is still running.
	vim.api.nvim_create_autocmd("BufEnter", {
		callback = function(ev)
			if vim.bo[ev.buf].buftype == "terminal" then
				local job = vim.b[ev.buf].terminal_job_id
				if job and vim.fn.jobwait({ job }, 0)[1] == -1 then
					vim.cmd.startinsert()
				end
			end
		end,
		desc = "enter terminal mode when entering a terminal buffer",
	})

vim.keymap.set("n", "<leader>qq", function()
	local failed = {}
	for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
		if
			vim.api.nvim_buf_is_loaded(bufnr)
			and vim.bo[bufnr].modified
			and vim.bo[bufnr].buftype == ""
			and vim.bo[bufnr].modifiable
			and not vim.bo[bufnr].readonly
			and vim.api.nvim_buf_get_name(bufnr) ~= ""
		then
			vim.api.nvim_buf_call(bufnr, function()
				local ok = pcall(vim.cmd, "silent! update")
				if not ok then
					failed[#failed + 1] = vim.api.nvim_buf_get_name(bufnr)
				end
			end)
		end
	end
	if #failed > 0 then
		vim.notify(("could not save: %s"):format(table.concat(failed, ", ")), vim.log.levels.WARN)
	end
	vim.cmd("quitall!")
end, { desc = "save all then quit" })

	vim.g.autosave_delay_ms = 4000 -- VS Code files.autoSaveDelay equivalent
	require("plugins.autosave")
	require("plugins.filetype")
	require("plugins.fugitive")
	require("plugins.fff")
	require("plugins.grug-far")
	require("plugins.linecounter")
	require("plugins.lspconfig")
	require("plugins.treesitter")
	require("plugins.aerial")
	require("plugins.nvim-tree")
	require("plugins.paste-image")
	require("plugins.snacks")
	require("plugins.trouble")
	require("plugins.zathura")
end
