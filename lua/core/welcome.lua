local M = {}

local LINEAS = {
  'bdev sandbox',
  '',
  'al arrancar',
  '  nvim <carpeta>    entrar al proyecto',
  '  nvim <archivo>    abrir el archivo',
  '',
  'dentro de nvim',
  '  :Explore          explorar la carpeta actual',
  '  :e <archivo>      abrir un archivo',
  '  :help             ayuda nativa',
  '  :qa               salir',
  '',
  '  q                 cerrar y empezar a editar',
}

local OPCIONES_VENTANA = { 'number', 'relativenumber', 'cursorline', 'signcolumn', 'wrap' }

local function centrar(lineas)
  local ancho = 0
  for _, linea in ipairs(lineas) do
    ancho = math.max(ancho, vim.fn.strdisplaywidth(linea))
  end

  local columnas = vim.o.columns
  local filas = vim.o.lines - vim.o.cmdheight
  local izquierda = math.max(0, math.floor((columnas - ancho) / 2))
  local arriba = math.max(0, math.floor((filas - #lineas) / 2))

  local salida = {}
  for _ = 1, arriba do
    salida[#salida + 1] = ''
  end
  local margen = string.rep(' ', izquierda)
  for _, linea in ipairs(lineas) do
    salida[#salida + 1] = linea == '' and '' or margen .. linea
  end
  return salida
end

function M.mostrar()
  if vim.fn.argc() ~= 0 or vim.g.bdev_bienvenida == 1 then
    return
  end

  local original = vim.api.nvim_get_current_buf()
  if vim.api.nvim_buf_get_name(original) ~= '' or vim.bo[original].buftype ~= '' then
    return
  end
  local lineas = vim.api.nvim_buf_get_lines(original, 0, -1, false)
  if #lineas > 1 or lineas[1] ~= '' then
    return
  end

  vim.g.bdev_bienvenida = 1

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, centrar(LINEAS))
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].swapfile = false

  local win = vim.api.nvim_get_current_win()
  local previas = {}
  for _, nombre in ipairs(OPCIONES_VENTANA) do
    previas[nombre] = vim.api.nvim_get_option_value(nombre, { win = win })
    local valor = nombre == 'signcolumn' and 'no' or false
    vim.api.nvim_set_option_value(nombre, valor, { win = win })
  end

  vim.api.nvim_create_autocmd('BufLeave', {
    buffer = buf,
    once = true,
    callback = function()
      if not vim.api.nvim_win_is_valid(win) then
        return
      end
      for nombre, valor in pairs(previas) do
        vim.api.nvim_set_option_value(nombre, valor, { win = win })
      end
    end,
  })

  vim.keymap.set('n', 'q', function()
    vim.cmd('enew')
  end, { buffer = buf, desc = 'Cerrar bienvenida' })

  vim.api.nvim_win_set_buf(win, buf)
end

vim.api.nvim_create_autocmd('VimEnter', { callback = M.mostrar })

return M
