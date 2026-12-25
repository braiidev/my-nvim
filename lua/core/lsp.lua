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

-- Python: pyright (tipos/diagnóstico) + ruff (lint/formato).
vim.lsp.config('pyright', {
  cmd = { 'pyright-langserver', '--stdio' },
  filetypes = { 'python' },
  root_markers = { 'pyproject.toml', 'pyrightconfig.json', 'requirements.txt', 'setup.py', '.git' },
  settings = {
    python = {
      analysis = {
        typeCheckingMode = 'basic',
        autoSearchPaths = true,
        useLibraryCodeForTypes = true,
      },
    },
  },
})

vim.lsp.config('ruff', {
  cmd = { 'ruff', 'server' },
  filetypes = { 'python' },
  root_markers = { 'pyproject.toml', 'ruff.toml', '.ruff.toml', '.git' },
})

vim.lsp.enable({ 'pyright', 'ruff' })

-- JS/TS/JSX/TSX: ts_ls; JSON/JSONC: jsonls (vscode-langservers-extracted).
vim.lsp.config('ts_ls', {
  cmd = { 'typescript-language-server', '--stdio' },
  filetypes = { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact' },
  root_markers = { 'package.json', 'tsconfig.json', 'jsconfig.json', '.git' },
})

vim.lsp.config('jsonls', {
  cmd = { 'vscode-json-language-server', '--stdio' },
  filetypes = { 'json', 'jsonc' },
  root_markers = { 'package.json', 'tsconfig.json', 'jsconfig.json', '.git' },
})

vim.lsp.enable({ 'ts_ls', 'jsonls' })

-- Lua: binario real dentro de esta config (gitignorado), no /usr/bin.
local luals = vim.fn.stdpath('config') .. '/bin/lua-language-server/bin/lua-language-server'
vim.lsp.config('lua_ls', {
  cmd = { luals },
  filetypes = { 'lua' },
  root_markers = { '.luarc.json', '.luarc.jsonc', '.stylua.toml', 'stylua.toml', '.git' },
  settings = {
    Lua = {
      runtime = { version = 'LuaJIT' },
      diagnostics = { globals = { 'vim' } },
      workspace = { checkThirdParty = false },
      telemetry = { enable = false },
    },
  },
})

vim.lsp.enable('lua_ls')

-- Web, YAML, shell y TOML: html, cssls, emmet, yamlls, bashls, taplo.
vim.lsp.config('html', {
  cmd = { 'vscode-html-language-server', '--stdio' },
  filetypes = { 'html' },
  root_markers = { 'package.json', '.git' },
  settings = {
    html = { validate = { styles = true, scripts = true } },
    css = { validate = true },
    javascript = { validate = true },
  },
})

vim.lsp.config('cssls', {
  cmd = { 'vscode-css-language-server', '--stdio' },
  filetypes = { 'css', 'scss', 'less' },
  root_markers = { 'package.json', '.git' },
  settings = {
    css = { validate = true },
    scss = { validate = true },
    less = { validate = true },
  },
})

vim.lsp.config('emmet_language_server', {
  cmd = { 'emmet-language-server', '--stdio' },
  filetypes = { 'html', 'css', 'javascriptreact', 'typescriptreact' },
  root_markers = { 'package.json', '.git' },
  init_options = { html = { options = { ['bem.enabled'] = true } } },
})

vim.lsp.config('yamlls', {
  cmd = { 'yaml-language-server', '--stdio' },
  filetypes = { 'yaml', 'yml' },
  root_markers = { '.git', 'package.json', 'pyproject.toml' },
  settings = {
    yaml = { validate = true, schemaStore = { enable = false } },
    redhat = { telemetry = { enabled = false } },
  },
})

vim.lsp.config('bashls', {
  cmd = { 'bash-language-server', 'start' },
  filetypes = { 'sh', 'bash' },
  root_markers = { '.git', '.shellcheckrc' },
})

vim.lsp.config('taplo', {
  cmd = { 'taplo', 'lsp', 'stdio' },
  filetypes = { 'toml' },
  root_markers = { '.git', 'taplo.toml', '.taplo.toml' },
})

vim.lsp.enable({ 'html', 'cssls', 'emmet_language_server', 'yamlls', 'bashls', 'taplo' })

return { capabilities = capabilities }
