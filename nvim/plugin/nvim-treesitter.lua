local ensure_installed = {
	"lua",
	"vim",
	"vimdoc",
	"query",
	"yaml",
	"toml",
	"scheme",
	"python",
	"make",
	"json",
	"llvm",
	"dockerfile",
	"git_rebase",
	"gitcommit",
	"gitattributes",
	"gitignore",
	"gomod",
	"go",
	"diff",
	"markdown",
	"markdown_inline",
	"javascript",
	"typescript",
	"tsx",
	"scss",
	"css",
	"html",
}

require("nvim-treesitter").setup()

do
	local installed = require("nvim-treesitter.config").get_installed("parsers")
	local missing = {}
	for _, lang in ipairs(ensure_installed) do
		if not vim.tbl_contains(installed, lang) then
			table.insert(missing, lang)
		end
	end
	if #missing > 0 then
		require("nvim-treesitter").install(missing)
	end
end

-- Filetypes mapped to their treesitter parser (only entries where they differ,
-- or where we want to be explicit). vim.treesitter.start() will auto-detect
-- by filetype for the rest.
local filetypes = {
	"lua",
	"vim",
	"help",
	"query",
	"yaml",
	"toml",
	"scheme",
	"python",
	"make",
	"json",
	"llvm",
	"dockerfile",
	"gitrebase",
	"gitcommit",
	"gitattributes",
	"gitignore",
	"gomod",
	"go",
	"diff",
	"markdown",
	"javascript",
	"javascriptreact",
	"typescript",
	"typescriptreact",
	"scss",
	"css",
	"html",
}

vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("TSStart", { clear = true }),
	pattern = filetypes,
	callback = function(args)
		pcall(vim.treesitter.start, args.buf)
		vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
	end,
})

vim.api.nvim_create_autocmd({ "BufEnter", "BufAdd", "BufNew", "BufNewFile", "BufWinEnter" }, {
	group = vim.api.nvim_create_augroup("TS_FOLD_WORKAROUND", { clear = true }),
	callback = function()
		vim.opt.foldmethod = "expr"
		vim.opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
		vim.opt.foldenable = false
	end,
})
