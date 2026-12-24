-- Gestor nativo: vim.pack (nvim >= 0.12), sin manager propio.
vim.pack.add({
  'https://github.com/ibhagwan/fzf-lua',
  { src = 'https://github.com/nvim-treesitter/nvim-treesitter', version = 'main' },
  { src = 'https://github.com/Saghen/blink.cmp', version = 'v1.10.2' },
  { src = 'https://github.com/MeanderingProgrammer/render-markdown.nvim', version = 'v8.15.0' },
}, { confirm = false })

require('fzf-lua').setup({})
require('core.treesitter')
require('blink.cmp').setup({ fuzzy = { implementation = 'lua' } })
require('render-markdown').setup({ enabled = false, render_modes = { 'n', 'c', 't' } })
