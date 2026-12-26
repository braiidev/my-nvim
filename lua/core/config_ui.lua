-- Panel flotante `:MyNvim config`: edita core.settings en vivo.

local settings = require('core.settings')
local M = {}

local function setup_hl()
  vim.api.nvim_set_hl(0, 'MyNvimConfigSection', { link = 'Title' })
  vim.api.nvim_set_hl(0, 'MyNvimConfigKey', { link = 'Normal' })
  vim.api.nvim_set_hl(0, 'MyNvimConfigValue', { link = 'Identifier' })
  vim.api.nvim_set_hl(0, 'MyNvimConfigOn', { link = 'DiagnosticOk' })
  vim.api.nvim_set_hl(0, 'MyNvimConfigOff', { link = 'Comment' })
  vim.api.nvim_set_hl(0, 'MyNvimConfigHint', { link = 'Comment' })
end

local function format_value(item, value)
  if item.type == 'bool' then
    return value and '[on]' or '[off]'
  end
  return tostring(value)
end

local function build_rows()
  local rows = {}
  for _, sec in ipairs(settings.schema) do
    rows[#rows + 1] = { kind = 'section', text = sec.section }
    for _, item in ipairs(sec.items) do
      rows[#rows + 1] = { kind = 'item', item = item }
    end
  end
  rows[#rows + 1] = { kind = 'hint', text = 'j/k mover · Espacio/Enter alternar · h/l cambiar · r reset · q cerrar' }
  return rows
end

local function cycle(item, current, dir)
  if item.type == 'bool' then
    return not current
  end
  local choices = item.choices
  local idx = 1
  for i, c in ipairs(choices) do
    if c == current then idx = i break end
  end
  idx = ((idx - 1 + dir) % #choices) + 1
  return choices[idx]
end

function M.open()
  setup_hl()
  local rows = build_rows()
  local width = 64
  for _, row in ipairs(rows) do
    if row.kind == 'item' then
      local w = vim.fn.strdisplaywidth(row.item.label) + 24
      if w > width then width = w end
    elseif row.kind == 'hint' then
      local w = vim.fn.strdisplaywidth(row.text) + 4
      if w > width then width = w end
    end
  end
  width = math.max(1, math.min(width, vim.o.columns - 4))
  local height = math.max(1, math.min(#rows, vim.o.lines - vim.o.cmdheight - 4))

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = 'mynvim_config'

  local row = math.max(0, math.floor((vim.o.lines - vim.o.cmdheight - height) / 2))
  local col = math.max(0, math.floor((vim.o.columns - width) / 2))
  local win = vim.api.nvim_open_win(buf, true, {
    relative = 'editor',
    width = width,
    height = height,
    row = row,
    col = col,
    style = 'minimal',
    border = 'rounded',
    title = ' MyNvim config ',
  })
  vim.wo[win].cursorline = true
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].wrap = false
  vim.wo[win].signcolumn = 'no'
  vim.wo[win].foldcolumn = '0'

  local ns = vim.api.nvim_create_namespace('mynvim_config')
  local selectable = {}

  local function render()
    local lines = {}
    local hl = {}
    local label_w = 0
    for _, r in ipairs(rows) do
      if r.kind == 'item' then
        label_w = math.max(label_w, vim.fn.strdisplaywidth(r.item.label))
      end
    end
    for i, r in ipairs(rows) do
      if r.kind == 'section' then
        lines[#lines + 1] = r.text
        hl[#hl + 1] = { i - 1, 0, #r.text, 'MyNvimConfigSection' }
      elseif r.kind == 'hint' then
        lines[#lines + 1] = r.text
        hl[#hl + 1] = { i - 1, 0, #r.text, 'MyNvimConfigHint' }
      else
        local value = settings.get(r.item.key)
        local text = string.format('  %-' .. label_w .. 's  %s', r.item.label, format_value(r.item, value))
        lines[#lines + 1] = text
        selectable[#selectable + 1] = i - 1
        local vstart = 2 + label_w + 2
        local vhl = (r.item.type == 'bool' and not value) and 'MyNvimConfigOff' or 'MyNvimConfigValue'
        hl[#hl + 1] = { i - 1, 0, #text, 'MyNvimConfigKey' }
        hl[#hl + 1] = { i - 1, vstart, #text, vhl }
      end
    end
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for _, h in ipairs(hl) do
      vim.api.nvim_buf_add_highlight(buf, ns, h[4], h[1], h[2], h[3])
    end
  end

  local function current_row()
    local l = vim.api.nvim_win_get_cursor(win)[1] - 1
    for _, r in ipairs(selectable) do
      if r == l then return l end
    end
    return nil
  end

  local function move(dir)
    local cur = vim.api.nvim_win_get_cursor(win)[1] - 1
    local target = nil
    if dir > 0 then
      for _, r in ipairs(selectable) do
        if r > cur then target = r break end
      end
      if not target then target = selectable[1] end
    else
      for i = #selectable, 1, -1 do
        if selectable[i] < cur then target = selectable[i] break end
      end
      if not target then target = selectable[#selectable] end
    end
    vim.api.nvim_win_set_cursor(win, { target + 1, 0 })
  end

  local function change(dir)
    local l = current_row()
    if not l then return end
    local r = rows[l + 1]
    local value = cycle(r.item, settings.get(r.item.key), dir)
    settings.set(r.item.key, value)
    render()
    vim.api.nvim_win_set_cursor(win, { l + 1, 0 })
  end

  local function close()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end

  render()
  vim.api.nvim_win_set_cursor(win, { selectable[1] + 1, 0 })

  local opts = { buffer = buf, nowait = true, silent = true }
  vim.keymap.set('n', 'j', function() move(1) end, opts)
  vim.keymap.set('n', 'k', function() move(-1) end, opts)
  vim.keymap.set('n', '<Down>', function() move(1) end, opts)
  vim.keymap.set('n', '<Up>', function() move(-1) end, opts)
  vim.keymap.set('n', '<Space>', function() change(1) end, opts)
  vim.keymap.set('n', '<CR>', function() change(1) end, opts)
  vim.keymap.set('n', 'l', function() change(1) end, opts)
  vim.keymap.set('n', 'h', function() change(-1) end, opts)
  vim.keymap.set('n', 'r', function()
    settings.reset()
    render()
    local l = current_row() or selectable[1]
    vim.api.nvim_win_set_cursor(win, { l + 1, 0 })
  end, opts)
  vim.keymap.set('n', 'q', close, opts)
  vim.keymap.set('n', '<Esc>', close, opts)

  return win
end

return M
