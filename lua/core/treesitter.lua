-- Resaltado e indentación con nvim-treesitter (P3.1).
-- Instala los parsers una vez (no-op si ya están) y los engancha por FileType.

local langs = {
  'bash', 'css', 'ecma', 'html', 'html_tags', 'javascript', 'json', 'jsx',
  'lua', 'markdown', 'markdown_inline', 'python', 'toml', 'tsx',
  'typescript', 'yaml',
}

local ft_lang = {
  sh = 'bash',
  javascriptreact = 'javascript',
  typescriptreact = 'tsx',
}

local fts = {
  'bash', 'css', 'html', 'javascript', 'javascriptreact', 'json', 'lua',
  'markdown', 'python', 'sh', 'toml', 'tsx', 'typescript',
  'typescriptreact', 'yaml',
}

vim.api.nvim_create_autocmd('FileType', {
  pattern = fts,
  callback = function(ev)
    local lang = ft_lang[ev.match] or ev.match
    vim.treesitter.start(ev.buf, lang)
    vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
  end,
})

require('nvim-treesitter').install(langs):wait(300000)
