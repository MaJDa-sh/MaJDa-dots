-- The Ollama server differs per machine/network: set OLLAMA_HOST in
-- ~/.config/fish/local.fish (e.g. http://192.168.1.10:11434). Defaults to localhost.
local ollama_url = vim.env.OLLAMA_HOST or "http://127.0.0.1:11434"
if not ollama_url:match("^https?://") then
  ollama_url = "http://" .. ollama_url
end

require("ollama").setup({
  model = "qwen2.5-coder:3b-16k",
  url = ollama_url,

  prompts = {
    AI_Edit = {
      prompt = [[
You are an expert programming assistant editing code in Neovim.
Follow the user's instructions and comments beginning with AI:.
Modify only the selected code.
Preserve the coding style and remove AI instruction comments.
Return ONLY the complete replacement code, without Markdown fences.

Filetype: $ftype

Selected code:
$sel

Additional instructions:
$input
]],
      input_label = "What should I change? (Enter for none): ",
      action = "replace",
    },
  },
})

vim.keymap.set(
  "v",
  "<leader>ai",
  ":<C-u>lua require('ollama').prompt('AI_Edit')<CR>",
  { desc = "Edit selected code with Ollama" }
)
