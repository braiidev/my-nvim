local opt = vim.o

opt.number = true
opt.relativenumber = true
opt.scrolloff = 8
opt.ignorecase = true
opt.smartcase = true
opt.undofile = true
opt.tabstop = 2
opt.shiftwidth = 2
opt.expandtab = true
opt.termguicolors = true
opt.cursorline = true
opt.splitbelow = true
opt.splitright = true
opt.clipboard = "unnamedplus"
opt.signcolumn = "yes"
opt.foldlevel = 0
opt.autoindent = true
opt.smartindent = true
opt.indentkeys = "0{,0},0},0>,:;,!^F"
opt.timeoutlen = 500

vim.cmd.colorscheme("flatline")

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
require 'core.welcome'
