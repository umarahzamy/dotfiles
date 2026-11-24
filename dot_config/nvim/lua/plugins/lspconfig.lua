-- LSP servers. Skips if binary not in $PATH.

-- native autocompletion (nvim 0.12): LSP via omnifunc (o) + buffer words (., w, b) ──
vim.opt.autocomplete = true
vim.opt.autocompletedelay = 250
vim.opt.complete = ".,w,b,o"
vim.opt.completeopt = "menuone,noselect,fuzzy"
vim.opt.pumborder = "rounded"
vim.opt.pumheight = 7
vim.opt.winborder = "rounded"

-- alt-j/k: navigate completion menu; fall back to cursor movement when closed
vim.keymap.set("i", "<A-j>", function()
	return vim.fn.pumvisible() == 1 and "<C-n>" or "<Down>"
end, { expr = true, desc = "complete: next" })
vim.keymap.set("i", "<A-k>", function()
	return vim.fn.pumvisible() == 1 and "<C-p>" or "<Up>"
end, { expr = true, desc = "complete: prev" })
vim.keymap.set("i", "<Tab>", function()
	return vim.fn.pumvisible() == 1 and "<C-y>" or "<Tab>"
end, { expr = true, desc = "complete: accept" })

-- typst: formatting owned by conform (typstyle); disable tinymist's embedded formatter
vim.lsp.config["tinymist"] = vim.lsp.config["tinymist"] or {}
vim.lsp.config["tinymist"].settings = { tinymist = { formatterMode = "disable" } }

-- cloud-init: validate user-data against the canonical cloud-config JSON schema.
-- The schema is self-contained; yaml-language-server fetches and caches it.
vim.lsp.config("yamlls", {
	settings = {
		yaml = {
			schemas = {
				["https://raw.githubusercontent.com/canonical/cloud-init/main/cloudinit/config/schemas/schema-cloud-config-v1.json"] = {
					"**/user-data",
				},
			},
		},
	},
})

vim.lsp.config("clangd", {
	cmd = { "clangd", "--background-index" },
})

-- Vue hybrid mode: load Vue's TypeScript plugin in vtsls.
-- mise keeps npm dependencies in a shared .mise/node_modules directory.
local vue_plugin_location = vim.fs.joinpath(
	vim.fn.fnamemodify(vim.fn.exepath("vue-language-server"), ":h:h"),
	".mise"
)
local vue_plugin = {
	name = "@vue/typescript-plugin",
	location = vue_plugin_location,
	enableForWorkspaceTypeScriptVersions = true,
	languages = { "vue" },
	configNamespace = "typescript",
}
vim.lsp.config("vtsls", {
	settings = {
		vtsls = {
			autoUseWorkspaceTsdk = true,
			tsserver = {
				globalPlugins = { vue_plugin },
			},
		},
	},
	filetypes = {
		"javascript",
		"javascriptreact",
		"typescript",
		"typescriptreact",
		"vue",
	},
})
vim.lsp.config("vue_ls", {
	-- mise's standalone install picked TypeScript 7, which lacks ts.server.protocol.
	-- Use each project's TypeScript SDK when available.
	cmd = function(dispatchers, config)
		local cmd = { "vue-language-server", "--stdio" }
		local root_dir = (config or {}).root_dir
		if root_dir then
			local tsdk = vim.fs.joinpath(root_dir, "node_modules", "typescript", "lib")
			if vim.fn.isdirectory(tsdk) == 1 then
				table.insert(cmd, "--tsdk=" .. tsdk)
			end
		end
		return vim.lsp.rpc.start(cmd, dispatchers)
	end,
})
-- attach handler: buffer-local keymaps (must be registered before servers attach) ──
vim.api.nvim_create_autocmd("LspAttach", {
	callback = function(ev)
		local map = function(mode, lhs, rhs, desc)
			vim.keymap.set(mode, lhs, rhs, { buffer = ev.buf, desc = "lsp: " .. desc })
		end
		map("n", "gd", vim.lsp.buf.definition, "go to definition")
		map("n", "K", vim.lsp.buf.hover, "hover")
		map({ "n", "x" }, "<leader>ca", vim.lsp.buf.code_action, "code action")
		map("n", "gr", vim.lsp.buf.references, "references")
		map("n", "[d", function()
			vim.diagnostic.jump({ count = -1 })
		end, "prev diagnostic")
		map("n", "]d", function()
			vim.diagnostic.jump({ count = 1 })
		end, "next diagnostic")
	end,
})

vim.lsp.enable({
	"ansiblels",
	"astro",
	"basedpyright",
	"bashls",
	"clangd",
	"cssls",
	"dockerls",
	"emmet_language_server",
	"gopls",
	"groovyls",
	"helm_ls",
	"html",
	"jdtls",
	"jsonls",
	"kotlin_language_server",
	"lua_ls",
	"luau_lsp",
	"phpactor",
	"rust_analyzer",
	"systemd_lsp",
	"svelte",
	"tailwindcss",
	"terraformls",
	"tinymist",
	"vtsls",
	"vue_ls",
	"yamlls",
})
