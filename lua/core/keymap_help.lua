-- Registro de mapas propios + `:KeymapHelp`.
--
-- keymap.lua mapea con M.map en vez de vim.keymap.set: cada mapa activo queda
-- registrado con su desc y la ayuda se arma de ahí. Lo comentado no existe, así
-- que no aparece; no hay lista fija que se desactualice.

local M = {}

M.entries = {}

function M.map(mode, lhs, rhs, opts)
  opts = opts or {}
  vim.keymap.set(mode, lhs, rhs, opts)
  local modos = type(mode) == 'table' and mode or { mode }
  for _, m in ipairs(modos) do
    table.insert(M.entries, { mode = m, lhs = lhs, desc = opts.desc or '' })
  end
end

-- Orden de las secciones en la ayuda.
local orden = {
  'Globales', 'Ventanas', 'Buffers', 'Tabs', 'Terminal', 'LSP',
  'Buscar', 'Git', 'Debug', 'IA', 'Generales', 'Insert', 'Visual',
}

local familias = {
  b = 'Buffers',
  w = 'Tabs',
  t = 'Terminal',
  l = 'LSP',
  f = 'Buscar',
  g = 'Git',
  d = 'Debug',
  a = 'IA',
}

local function mostrar(lhs)
  return (lhs:gsub('<[Ll]eader>', function()
    return vim.g.mapleader or '\\'
  end))
end

local function grupo(mode, lhs)
  if mode == 't' then return 'Terminal' end
  if mode == 'i' then return 'Insert' end
  if mode == 'v' or mode == 'x' or mode == 's' then return 'Visual' end
  local leader = vim.g.mapleader or '\\'
  if lhs:sub(1, #leader) ~= leader then return 'Globales' end
  local sufijo = lhs:sub(#leader + 1, #leader + 1)
  if familias[sufijo] then return familias[sufijo] end
  if sufijo:match('[sSxz]') then return 'Ventanas' end
  return 'Generales'
end

function M.open()
  local secciones = {}
  local vistos = {}
  for _, item in ipairs(M.entries) do
    if item.desc ~= '' then
      local clave = item.mode .. '|' .. item.lhs .. '|' .. item.desc
      if not vistos[clave] then
        vistos[clave] = true
        local lhs = mostrar(item.lhs)
        local titulo = grupo(item.mode, lhs)
        secciones[titulo] = secciones[titulo] or {}
        table.insert(secciones[titulo], { lhs = lhs, desc = item.desc })
      end
    end
  end

  local ancho_lhs = 12
  for _, items in pairs(secciones) do
    for _, item in ipairs(items) do
      ancho_lhs = math.max(ancho_lhs, vim.fn.strdisplaywidth(item.lhs))
    end
  end

  local lines = {}
  for _, titulo in ipairs(orden) do
    local items = secciones[titulo]
    if items and #items > 0 then
      if #lines > 0 then table.insert(lines, '') end
      table.insert(lines, '── ' .. titulo .. ' ──')
      table.sort(items, function(a, b) return a.lhs < b.lhs end)
      for _, item in ipairs(items) do
        table.insert(lines, string.format('  %-' .. ancho_lhs .. 's  %s', item.lhs, item.desc))
      end
    end
  end
  table.insert(lines, '')
  table.insert(lines, '  q: cerrar')

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].filetype = 'keymap_help'

  local ancho = 60
  for _, l in ipairs(lines) do
    ancho = math.max(ancho, vim.fn.strdisplaywidth(l) + 4)
  end
  ancho = math.max(1, math.min(ancho, vim.o.columns - 4))
  local alto = math.max(1, math.min(#lines, vim.o.lines - vim.o.cmdheight - 4))
  local fila = math.max(0, math.floor((vim.o.lines - vim.o.cmdheight - alto) / 2))
  local col = math.max(0, math.floor((vim.o.columns - ancho) / 2))

  local win = vim.api.nvim_open_win(buf, true, {
    relative = 'editor',
    width = ancho,
    height = alto,
    row = fila,
    col = col,
    style = 'minimal',
    border = 'rounded',
    title = ' Atajos ',
  })
  vim.keymap.set('n', 'q', function()
    vim.api.nvim_win_close(win, true)
  end, { buffer = buf, desc = 'Cerrar ayuda' })
end

vim.api.nvim_create_user_command('KeymapHelp', function()
  M.open()
end, { nargs = 0, desc = 'Atajos agrupados por familia' })

return M
