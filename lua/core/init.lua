local opt = vim.o

-- Opciones fijas (las gestionables viven en core.settings y el panel :MyNvim config).
opt.termguicolors = true
opt.foldlevel = 0
opt.indentkeys = "0{,0},0},0>,:;,!^F"
opt.timeoutlen = 500

require('core.settings').apply()

opt.laststatus = 3
opt.statusline = "%{%v:lua.require('core.statusline').draw()%}"
require('core.statusline').refresh()

-- `nvim <carpeta>` aterriza en el explorador nativo (netrw), no en un buffer vacío.
vim.api.nvim_create_autocmd("BufEnter", {
  callback = function()
    if vim.bo.filetype ~= "netrw" and vim.fn.isdirectory(vim.fn.expand("%:p")) == 1 then
      vim.cmd("Explore")
    end
  end,
})

require 'core.keymap'
require 'core.explorer'
require 'core.welcome'
require 'core.packages'
