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

require('core.tabline')
opt.showtabline = 2
opt.tabline = "%{%v:lua.require('core.tabline').draw()%}"

-- `nvim <carpeta>` abre el mismo layout que `,e`: explorador netrw 25% + main vacío.
local opening_dir = false
vim.api.nvim_create_autocmd("BufEnter", {
  callback = function()
    if opening_dir then
      return
    end
    local path = vim.fn.expand("%:p")
    if path == "" or vim.bo.filetype == "netrw" or vim.fn.isdirectory(path) ~= 1 then
      return
    end
    opening_dir = true
    local ok, err = pcall(function()
      local w = vim.api.nvim_get_current_win()
      vim.cmd("silent Explore " .. vim.fn.fnameescape(path))
      local wins = vim.api.nvim_tabpage_list_wins(vim.api.nvim_win_get_tabpage(w))
      if #wins ~= 1 then
        return
      end
      vim.cmd("rightbelow vsplit")
      vim.cmd("enew")
      local main = vim.api.nvim_get_current_win()
      if main ~= w then
        pcall(vim.api.nvim_win_set_width, w, math.max(1, math.floor(vim.o.columns * 25 / 100)))
        vim.api.nvim_set_current_win(w)
      end
    end)
    opening_dir = false
    if not ok then
      vim.notify("No se pudo abrir carpeta: " .. tostring(err), vim.log.levels.ERROR)
    end
  end,
})

require 'core.keymap'
require 'core.explorer'
require 'core.welcome'
require 'core.packages'
