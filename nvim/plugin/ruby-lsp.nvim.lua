local ok, ruby_lsp = pcall(require, "ruby-lsp")
if not ok then
	return
end

ruby_lsp.setup({
	autodetect_tools = true,
	lspconfig = {
		root_markers = { "Gemfile", "gems.rb" },
		init_options = {
			formatter = "rubocop",
			linters = { "rubocop" },
		},
	},
})

-- Ensure ruby-lsp's process cwd matches the resolved project root, not nvim's
-- launch dir. Without this, opening a Rails app from a parent (monorepo) dir
-- makes Bundler look for the Gemfile in the wrong place.
vim.api.nvim_create_autocmd({ "BufReadPre", "BufNewFile" }, {
	group = vim.api.nvim_create_augroup("RubyLspCwd", { clear = true }),
	pattern = { "*.rb", "*.erb", "*.rake", "*.gemspec", "Gemfile", "Rakefile" },
	callback = function(args)
		local root = vim.fs.root(args.buf, { "Gemfile", "gems.rb" })
		if root then
			vim.lsp.config("ruby_lsp", { cmd_cwd = root })
		end
	end,
})
