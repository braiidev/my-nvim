-- Bienvenida de my-nvim: dashboard nativo (sin plugins), toggleable con
-- `:MyNvim welcome [on|off|toggle]` y persistido en core.settings.

local M = {}

local OPCIONES_VENTANA = { 'number', 'relativenumber', 'cursorline', 'signcolumn', 'wrap' }

local function setup_hl()
  vim.api.nvim_set_hl(0, 'MyNvimWelcomeTitle', { link = 'Function' })
  vim.api.nvim_set_hl(0, 'MyNvimWelcomeSection', { link = 'Statement' })
  vim.api.nvim_set_hl(0, 'MyNvimWelcomeKey', { link = 'Special' })
  vim.api.nvim_set_hl(0, 'MyNvimWelcomeDesc', { link = 'Normal' })
  vim.api.nvim_set_hl(0, 'MyNvimWelcomeMuted', { link = 'Comment' })
  vim.api.nvim_set_hl(0, 'MyNvimWelcomeBadge', { link = 'DiagnosticWarn' })
end

local function git_head()
  local ok, r = pcall(vim.system, { 'git', '-C', vim.fn.stdpath('config'), 'rev-parse', '--short', 'HEAD' },
    { text = true })
  if not ok then return '?' end
  local res = r:wait()
  if res.code ~= 0 then return '?' end
  return vim.trim(res.stdout or '?')
end

local function secciones()
  return {
    {
      title = 'Empezar',
      items = {
        { 'nvim <carpeta>', 'entrar al proyecto' },
        { 'nvim <archivo>', 'abrir el archivo' },
        { ':Explore', 'explorar la carpeta actual' },
        { ':e <archivo>', 'abrir un archivo' },
        { ':help', 'ayuda nativa' },
        { ':qa', 'salir' },
      },
    },
    {
      title = 'Buscar',
      items = {
        { ',ff', 'archivos' },
        { ',fg', 'texto' },
        { ',fb', 'buffers' },
        { ',fh', 'ayuda' },
        { ',fr', 'recientes' },
        { ',fl', 'símbolos' },
      },
    },
    {
      title = 'Editar / LSP',
      items = {
        { ',ld', 'definición' },
        { ',lr', 'renombrar' },
        { ',la', 'acciones de código' },
        { ',lf', 'formatear' },
        { ',lx', 'diagnósticos' },
        { ',m', 'preview Markdown' },
      },
    },
    {
      title = 'MyNvim',
      items = {
        { ':MyNvim config', 'panel de ajustes' },
        { ':MyNvim status', 'estado de la config' },
        { ':MyNvim update', 'actualizar y reiniciar' },
        { ':MyNvim health', 'chequeos' },
        { ',h', 'ayuda de atajos' },
        { 'q', 'cerrar bienvenida' },
      },
    },
  }
end

local function line_width(cells)
  local w = 0
  for _, c in ipairs(cells) do
    w = w + vim.fn.strdisplaywidth(c.text)
  end
  return w
end

local function section_lines(sec, key_w)
  local out = {}
  out[#out + 1] = { { text = sec.title, hl = 'MyNvimWelcomeSection' } }
  for _, item in ipairs(sec.items) do
    local key = item[1]
    local pad = string.rep(' ', math.max(1, key_w - vim.fn.strdisplaywidth(key) + 2))
    out[#out + 1] = {
      { text = '  ' .. key .. pad, hl = 'MyNvimWelcomeKey' },
      { text = item[2], hl = 'MyNvimWelcomeDesc' },
    }
  end
  return out
end

local function build()
  setup_hl()
  local secs = secciones()
  local key_w = 0
  for _, sec in ipairs(secs) do
    for _, item in ipairs(sec.items) do
      key_w = math.max(key_w, vim.fn.strdisplaywidth(item[1]))
    end
  end

  local blocks = {}
  for _, sec in ipairs(secs) do
    blocks[#blocks + 1] = section_lines(sec, key_w)
  end

  local function join_blocks(list)
    local out = {}
    for i, b in ipairs(list) do
      if i > 1 then out[#out + 1] = { { text = '', hl = '' } } end
      for _, l in ipairs(b) do out[#out + 1] = l end
    end
    return out
  end

  local left = join_blocks({ blocks[1], blocks[2] })
  local right = join_blocks({ blocks[3], blocks[4] })
  local left_w, right_w = 0, 0
  for _, l in ipairs(left) do left_w = math.max(left_w, line_width(l)) end
  for _, l in ipairs(right) do right_w = math.max(right_w, line_width(l)) end

  local gap = 4
  local two_cols = (left_w + gap + right_w) <= (vim.o.columns - 4)
  local rows = {}
  if two_cols then
    local n = math.max(#left, #right)
    for i = 1, n do
      local l = left[i] or {}
      local r = right[i] or {}
      local cells = {}
      for _, c in ipairs(l) do cells[#cells + 1] = c end
      local pad = left_w - line_width(l) + gap
      cells[#cells + 1] = { text = string.rep(' ', pad), hl = '' }
      for _, c in ipairs(r) do cells[#cells + 1] = c end
      rows[#rows + 1] = { cells = cells, center = false }
    end
  else
    for _, r in ipairs(join_blocks(blocks)) do
      rows[#rows + 1] = { cells = r, center = false }
    end
  end

  local block_w = 0
  for _, row in ipairs(rows) do block_w = math.max(block_w, line_width(row.cells)) end

  local v = vim.version()
  local update = require('core.update')
  local avail = update.available or 0
  local upd_text = avail > 0
    and string.format('↑%d actualización disponible — :MyNvim update', avail)
    or 'al día'
  local head = git_head()

  local header = {
    { cells = { { text = 'my-nvim', hl = 'MyNvimWelcomeTitle' } }, center = true },
    { cells = {
        { text = string.format('Neovim %d.%d.%d  ·  config %s  ·  ', v.major, v.minor, v.patch, head), hl = 'MyNvimWelcomeMuted' },
        { text = upd_text, hl = avail > 0 and 'MyNvimWelcomeBadge' or 'MyNvimWelcomeMuted' },
      }, center = true },
  }
  local footer = {
    { cells = { { text = ':MyNvim welcome off  para ocultar esta pantalla', hl = 'MyNvimWelcomeMuted' } }, center = true },
  }

  local all = {}
  for _, h in ipairs(header) do all[#all + 1] = h end
  all[#all + 1] = { cells = { { text = '', hl = '' } }, center = false }
  for _, r in ipairs(rows) do all[#all + 1] = r end
  all[#all + 1] = { cells = { { text = '', hl = '' } }, center = false }
  for _, f in ipairs(footer) do all[#all + 1] = f end

  local columnas = vim.o.columns
  local filas = vim.api.nvim_win_get_height(0)
  if filas <= 0 then
    filas = vim.o.lines - vim.o.cmdheight - 1
  end
  local izquierda = math.max(0, math.floor((columnas - block_w) / 2))
  local arriba = math.max(0, math.floor((filas - #all) / 2))

  local lines, hls = {}, {}
  for _ = 1, arriba do lines[#lines + 1] = '' end
  local margin = string.rep(' ', izquierda)
  for i, row in ipairs(all) do
    local cells = row.cells
    local row_w = line_width(cells)
    local extra = row.center and math.max(0, math.floor((block_w - row_w) / 2)) or 0
    local text = margin .. string.rep(' ', extra)
    local byte_col = #text
    for _, c in ipairs(cells) do
      if c.hl ~= '' and c.text ~= '' then
        hls[#hls + 1] = { arriba + i - 1, byte_col, byte_col + #c.text, c.hl }
      end
      text = text .. c.text
      byte_col = byte_col + #c.text
    end
    lines[#lines + 1] = text
  end
  return lines, hls
end

function M.mostrar()
  if not require('core.settings').get('welcome') then
    return
  end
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

  local lines, hls = build()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local ns = vim.api.nvim_create_namespace('mynvim_welcome')
  for _, h in ipairs(hls) do
    vim.api.nvim_buf_add_highlight(buf, ns, h[4], h[1], h[2], h[3])
  end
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
