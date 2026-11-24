-- nvim-lint: standalone linters complementing LSP diagnostics.
-- Tools installed via mise (see ~/.config/mise/config.toml).
local lint = require("lint")

lint.linters_by_ft = {
	bash = { "shellcheck" },
	c = { "clangtidy" },
	cpp = { "clangtidy" },
	css = { "biomejs" },
	dockerfile = { "hadolint" },
	html = { "biomejs" },
	javascript = { "biomejs" },
	javascriptreact = { "biomejs" },
	json = { "biomejs" },
	jsonc = { "biomejs" },
	lua = { "selene" },
	python = { "ruff" },
	sh = { "shellcheck" },
	sql = { "sqlfluff" },
	terraform = { "tflint" },
	toml = { "tombi" },
	typescript = { "biomejs" },
	typescriptreact = { "biomejs" },
	yaml = { "yamllint" },
	-- ansiblels runs ansible-lint, whose yamllint rule covers these files.
	["yaml.ansible"] = {},
}

-- Match Conform's Biome behavior: find the nearest project-local executable
-- from the buffer path, use the nearest Biome config directory as cwd, and
-- fall back to the global executable if the project has no local install.
local biome = require("lint.linters.biomejs")
lint.linters.biomejs = function()
	local filename = vim.api.nvim_buf_get_name(0)
	local dirname = vim.fn.fnamemodify(filename, ":p:h")
	local config_root = vim.fs.root(dirname, {
		"biome.json",
		"biome.jsonc",
		".biome.json",
		".biome.jsonc",
	})

	local executable = vim.fn.has("win32") == 1 and "biome.cmd" or "biome"
	local cmd = executable
	local dir = dirname
	while dir do
		local candidate = vim.fs.joinpath(dir, "node_modules", ".bin", executable)
		if vim.fn.executable(candidate) == 1 then
			cmd = candidate
			break
		end
		local parent = vim.fs.dirname(dir)
		if parent == dir then
			break
		end
		dir = parent
	end

	return vim.tbl_deep_extend("force", biome, { cmd = cmd, cwd = config_root })
end

-- selene reads selene.toml from the process cwd, which nvim-lint does not set.
-- Point it at this config's selene.toml for files inside this config.
local selene = require("lint.linters.selene")
lint.linters.selene = function()
	if not vim.startswith(vim.api.nvim_buf_get_name(0), vim.fn.stdpath("config")) then
		return selene
	end
	return vim.tbl_deep_extend("force", selene, {
		args = { "--config", vim.fn.stdpath("config") .. "/selene.toml", "--display-style", "json", "-" },
	})
end

-- Trigger: on write. The autosave plugin writes on debounce while you keep
-- typing, so linting follows your thinking pause automatically.
vim.api.nvim_create_autocmd("BufWritePost", {
	callback = function()
		lint.try_lint()
	end,
	desc = "nvim-lint: lint on save",
})
