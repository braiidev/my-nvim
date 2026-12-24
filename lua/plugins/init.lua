-- Gestor nativo: vim.pack (nvim >= 0.12), sin manager propio.
vim.pack.add({
  'https://github.com/ibhagwan/fzf-lua',
}, { confirm = false })

require('fzf-lua').setup({})
