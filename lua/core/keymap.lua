local map = require('core.keymap_help').map

-- Guardar y salir
map('n', '<C-s>', ':w<CR>', { desc = 'Guardar archivo' })
map('i', '<C-s>', '<C-o>:w<CR>', { desc = 'Guardar archivo' })
map('n', '<C-q>', ':qa<CR>', { desc = 'Salir de nvim' })

-- Ventanas (espejo de tmux, que mueve panes con Alt+hjkl)
map('n', '<C-h>', '<C-w>h', { desc = 'Ventana izquierda' })
map('n', '<C-j>', '<C-w>j', { desc = 'Ventana abajo' })
map('n', '<C-k>', '<C-w>k', { desc = 'Ventana arriba' })
map('n', '<C-l>', '<C-w>l', { desc = 'Ventana derecha' })
map('n', '<leader>s', ':split<CR>', { desc = 'Split horizontal' })
map('n', '<leader>S', ':vsplit<CR>', { desc = 'Split vertical' })
map('n', '<leader>x', ':q<CR>', { desc = 'Cerrar ventana' })

-- Zoom de ventana: maximiza en una tab transitoria y restaura al repetir.
local zoom_tab = nil
local function zoom()
  if zoom_tab
    and vim.api.nvim_tabpage_is_valid(zoom_tab)
    and vim.api.nvim_get_current_tabpage() == zoom_tab then
    vim.cmd('tabclose')
    zoom_tab = nil
  else
    vim.cmd('tab split')
    zoom_tab = vim.api.nvim_get_current_tabpage()
  end
end
map('n', '<leader>z', zoom, { desc = 'Zoom de ventana (toggle)' })

-- Explorador
map('n', '<leader>e', ':Lexplore<CR>', { desc = 'Explorador on/off' })

-- Mover línea/bloque
map('n', '<leader>j', ':move .+1<CR>==', { desc = 'Mover línea abajo' })
map('n', '<leader>k', ':move .-2<CR>==', { desc = 'Mover línea arriba' })
map('v', '<leader>j', ":move '>+1<CR>gv=gv", { desc = 'Mover bloque abajo' })
map('v', '<leader>k', ":move '<-2<CR>gv=gv", { desc = 'Mover bloque arriba' })

-- Buffers
map('n', '<leader>bc', ':enew<CR>', { desc = 'Buffer: nuevo' })
map('n', '<leader>bx', ':bdelete<CR>', { desc = 'Buffer: cerrar' })
map('n', '<leader>bX', ':bdelete!<CR>', { desc = 'Buffer: cerrar forzado' })
map('n', '<leader>bn', ':bnext<CR>', { desc = 'Buffer: siguiente' })
map('n', '<leader>bb', ':bprevious<CR>', { desc = 'Buffer: anterior' })
map('n', '<leader>bl', ':buffers<CR>', { desc = 'Buffer: listar' })

-- Tabs
map('n', '<leader>wc', ':tabnew<CR>', { desc = 'Tab: nueva' })
map('n', '<leader>wx', function()
  if vim.fn.tabpagenr('$') > 1 then
    vim.cmd('tabclose')
  else
    vim.notify('Última tab: usá <C-q> para salir', vim.log.levels.WARN)
  end
end, { desc = 'Tab: cerrar' })
map('n', '<leader>wn', ':tabnext<CR>', { desc = 'Tab: siguiente' })
map('n', '<leader>wb', ':tabprevious<CR>', { desc = 'Tab: anterior' })
map('n', '<leader>wl', ':tabs<CR>', { desc = 'Tab: listar' })

-- Terminal
local function archivo_actual()
  local archivo = vim.api.nvim_buf_get_name(0)
  if archivo == '' or vim.fn.filereadable(archivo) == 0 then
    vim.notify('El buffer no tiene un archivo real', vim.log.levels.WARN)
    return nil
  end
  return archivo
end

local function abrir_terminal(cmd, volver)
  local anterior = vim.api.nvim_get_current_win()
  vim.cmd('split')
  vim.cmd('resize 8')
  if cmd then
    vim.cmd('terminal ' .. cmd)
  else
    vim.cmd('terminal')
  end
  if volver and vim.api.nvim_win_is_valid(anterior) then
    vim.cmd('wincmd p')
  end
end

map('n', '<leader>tc', function()
  abrir_terminal()
end, { desc = 'Terminal: abrir' })
map('n', '<leader>tx', function()
  if vim.bo.buftype == 'terminal' then
    vim.cmd('bdelete!')
  else
    vim.notify('No estás en una terminal', vim.log.levels.WARN)
  end
end, { desc = 'Terminal: cerrar' })
map('n', '<leader>tp', function()
  local archivo = archivo_actual()
  if archivo then
    abrir_terminal('python3 ' .. vim.fn.shellescape(archivo), true)
  end
end, { desc = 'Terminal: correr Python' })
map('n', '<leader>tj', function()
  local archivo = archivo_actual()
  if archivo then
    abrir_terminal('node ' .. vim.fn.shellescape(archivo), true)
  end
end, { desc = 'Terminal: correr Node' })
map('n', '<leader>tw', function()
  local dir = vim.fn.expand('%:p:h')
  if dir == '' then
    dir = vim.fn.getcwd()
  end
  abrir_terminal(
    'python3 -m http.server 8080 --bind 127.0.0.1 --directory ' .. vim.fn.shellescape(dir),
    true
  )
end, { desc = 'Terminal: servidor web localhost:8080' })

-- En terminal, <Esc> sale a modo normal (no se manda al programa).
map('t', '<Esc>', '<C-\\><C-n>', { desc = 'Terminal: salir a modo normal' })

vim.api.nvim_create_autocmd('TermOpen', {
  callback = function()
    vim.opt_local.number = false
    vim.opt_local.relativenumber = false
    vim.opt_local.cursorline = false
    vim.opt_local.signcolumn = 'no'
    vim.cmd('startinsert')
  end,
})

-- Insert
map('i', 'jk', '<Esc>', { desc = 'Salir de insert' })

-- Visual: mantener la línea en el centro al moverse
map('v', 'j', 'gjzz', { desc = 'Bajar centrado' })
map('v', 'k', 'gkzz', { desc = 'Subir centrado' })

-- Limpiar búsqueda
map('n', '<Esc>', ':nohlsearch<CR>', { desc = 'Limpiar búsqueda' })
map('v', '<Esc>', ':nohlsearch<CR><Esc>', { desc = 'Limpiar búsqueda y salir de visual' })

-- ============================================================================
-- Pendientes: escritos pero comentados hasta que exista su pieza.
-- ============================================================================

-- Recarga de config: :source no recarga módulos Lua cacheados.
-- map('n', '<F5>', ':source $MYVIMRC<CR>', { desc = 'Recargar config' })

-- Ayuda de atajos (A1.3).
map('n', '<leader>h', ':KeymapHelp<CR>', { desc = 'Ayuda de atajos' })

-- Buscar (P2: telescope).
-- map('n', '<leader>ff', function() require('telescope.builtin').find_files() end, { desc = 'Buscar: archivos' })
-- map('n', '<leader>fg', function() require('telescope.builtin').live_grep() end, { desc = 'Buscar: texto' })
-- map('n', '<leader>fb', function() require('telescope.builtin').buffers() end, { desc = 'Buscar: buffers' })
-- map('n', '<leader>fh', function() require('telescope.builtin').help_tags() end, { desc = 'Buscar: ayuda' })
-- map('n', '<leader>fr', function() require('telescope.builtin').oldfiles() end, { desc = 'Buscar: recientes' })
-- map('n', '<leader>fl', function() require('telescope.builtin').lsp_document_symbols() end, { desc = 'Buscar: símbolos' })

-- LSP (P4).
-- map('n', '<leader>ld', vim.lsp.buf.definition, { desc = 'LSP: definición' })
-- map('n', '<leader>lD', vim.lsp.buf.declaration, { desc = 'LSP: declaración' })
-- map('n', '<leader>li', vim.lsp.buf.implementation, { desc = 'LSP: implementación' })
-- map('n', '<leader>lt', vim.lsp.buf.type_definition, { desc = 'LSP: tipo' })
-- map('n', '<leader>lR', vim.lsp.buf.references, { desc = 'LSP: referencias' })
-- map('n', '<leader>lr', vim.lsp.buf.rename, { desc = 'LSP: rename' })
-- map('n', '<leader>la', vim.lsp.buf.code_action, { desc = 'LSP: code action' })
-- map('n', '<leader>lf', function() vim.lsp.buf.format({ async = true }) end, { desc = 'LSP: formatear' })
-- map('n', '<leader>lx', vim.diagnostic.setloclist, { desc = 'LSP: diagnósticos' })

-- Git (P2: gitsigns). La familia no fuerza CRUD.
-- map('n', '<leader>ga', function() require('gitsigns').stage_hunk() end, { desc = 'Git: stage hunk' })
-- map('n', '<leader>gn', function() require('gitsigns').nav_hunk('next') end, { desc = 'Git: hunk siguiente' })
-- map('n', '<leader>gp', function() require('gitsigns').nav_hunk('prev') end, { desc = 'Git: hunk anterior' })
-- map('n', '<leader>gb', function() require('gitsigns').blame_line() end, { desc = 'Git: blame' })
-- map('n', '<leader>gd', function() require('gitsigns').diffthis() end, { desc = 'Git: diff' })
-- map('n', '<leader>gr', function() require('gitsigns').reset_hunk() end, { desc = 'Git: reset hunk' })

-- Markdown (P3: render-markdown).
-- map('n', '<leader>m', function() require('render-markdown').command('toggle') end, { desc = 'Markdown: preview' })

-- Debug (M5) e IA (fase posterior): familias reservadas <leader>d y <leader>a.
