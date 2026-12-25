-- LSP nativo (P4): diagnósticos y capacidades para blink.cmp.
-- Cada átomo de servidor agrega acá su vim.lsp.config(...) + vim.lsp.enable(...).

vim.diagnostic.config({
  virtual_text = true,
  signs = true,
  underline = true,
  severity_sort = true,
  float = { border = 'rounded', source = true },
})

local capabilities = require('blink.cmp').get_lsp_capabilities(nil, true)
vim.lsp.config('*', { capabilities = capabilities })

return { capabilities = capabilities }
