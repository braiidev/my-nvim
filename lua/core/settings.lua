-- Ajustes de my-nvim: defaults, persistencia y aplicación en vivo.
-- Se guardan en stdpath('state')/my-nvim/settings.json (fuera del repo git).

local M = {}

local THEMES = {
  'flatline', 'habamax', 'retrobox', 'quiet', 'zaibatsu', 'lunaperche',
  'sorbet', 'unokai',
}

M.defaults = {
  theme = 'flatline',
  number = true,
  relativenumber = true,
  cursorline = true,
  signcolumn = 'yes',
  wrap = true,
  scrolloff = 8,
  ignorecase = true,
  smartcase = true,
  hlsearch = false,
  incsearch = true,
  tabstop = 2,
  shiftwidth = 2,
  expandtab = true,
  undofile = true,
  clipboard = 'unnamedplus',
  autoindent = true,
  smartindent = true,
  splitbelow = true,
  splitright = true,
  welcome = true,
  update_check = true,
}

M.schema = {
  { section = 'Apariencia', items = {
    { key = 'theme', label = 'Tema', type = 'choice', choices = THEMES },
    { key = 'number', label = 'Números de línea', type = 'bool' },
    { key = 'relativenumber', label = 'Números relativos', type = 'bool' },
    { key = 'cursorline', label = 'Resaltar línea actual', type = 'bool' },
    { key = 'signcolumn', label = 'Columna de signos', type = 'choice', choices = { 'yes', 'auto', 'no' } },
    { key = 'wrap', label = 'Ajuste de línea (wrap)', type = 'bool' },
    { key = 'scrolloff', label = 'Margen de scroll', type = 'choice', choices = { 0, 4, 8, 12, 16 } },
  } },
  { section = 'Búsqueda', items = {
    { key = 'ignorecase', label = 'Ignorar mayúsculas', type = 'bool' },
    { key = 'smartcase', label = 'Smartcase', type = 'bool' },
    { key = 'hlsearch', label = 'Resaltar resultados', type = 'bool' },
    { key = 'incsearch', label = 'Búsqueda incremental', type = 'bool' },
  } },
  { section = 'Edición', items = {
    { key = 'tabstop', label = 'Ancho de tab', type = 'choice', choices = { 2, 4 } },
    { key = 'shiftwidth', label = 'Sangría (shiftwidth)', type = 'choice', choices = { 2, 4 } },
    { key = 'expandtab', label = 'Tabs como espacios', type = 'bool' },
    { key = 'undofile', label = 'Deshacer persistente', type = 'bool' },
    { key = 'clipboard', label = 'Portapapeles', type = 'choice', choices = { 'unnamedplus', 'none' } },
    { key = 'autoindent', label = 'Autoindentación', type = 'bool' },
    { key = 'smartindent', label = 'Smartindent', type = 'bool' },
  } },
  { section = 'Ventanas', items = {
    { key = 'splitbelow', label = 'Split abajo', type = 'bool' },
    { key = 'splitright', label = 'Split a la derecha', type = 'bool' },
  } },
  { section = 'MyNvim', items = {
    { key = 'welcome', label = 'Bienvenida al iniciar', type = 'bool' },
    { key = 'update_check', label = 'Chequear actualizaciones', type = 'bool' },
  } },
}

local state_dir = vim.fn.stdpath('state') .. '/my-nvim'
local file = state_dir .. '/settings.json'

local function copy(t)
  local out = {}
  for k, v in pairs(t) do out[k] = v end
  return out
end

M.values = copy(M.defaults)

local function valid(key, value)
  if M.defaults[key] == nil then return false end
  if type(M.defaults[key]) ~= type(value) then return false end
  for _, sec in ipairs(M.schema) do
    for _, item in ipairs(sec.items) do
      if item.key == key and item.type == 'choice' then
        for _, c in ipairs(item.choices) do
          if c == value then return true end
        end
        return false
      end
    end
  end
  return true
end

function M.load()
  M.values = copy(M.defaults)
  local f = io.open(file, 'r')
  if not f then return M.values end
  local txt = f:read('*a')
  f:close()
  local ok, data = pcall(vim.json.decode, txt)
  if ok and type(data) == 'table' then
    for k, v in pairs(data) do
      if valid(k, v) then M.values[k] = v end
    end
  end
  return M.values
end

function M.save()
  pcall(vim.fn.mkdir, state_dir, 'p')
  local f = io.open(file, 'w')
  if f then
    f:write(vim.json.encode(M.values))
    f:close()
  end
end

function M.get(key)
  return M.values[key]
end

function M.apply()
  local s = M.values
  vim.o.number = s.number
  vim.o.relativenumber = s.relativenumber
  vim.o.cursorline = s.cursorline
  vim.o.signcolumn = s.signcolumn
  vim.o.wrap = s.wrap
  vim.o.scrolloff = s.scrolloff
  vim.o.ignorecase = s.ignorecase
  vim.o.smartcase = s.smartcase
  vim.o.hlsearch = s.hlsearch
  vim.o.incsearch = s.incsearch
  vim.o.tabstop = s.tabstop
  vim.o.shiftwidth = s.shiftwidth
  vim.o.expandtab = s.expandtab
  vim.o.undofile = s.undofile
  vim.o.clipboard = s.clipboard == 'none' and '' or s.clipboard
  vim.o.autoindent = s.autoindent
  vim.o.smartindent = s.smartindent
  vim.o.splitbelow = s.splitbelow
  vim.o.splitright = s.splitright
  if s.theme == 'flatline' then
    pcall(vim.cmd.colorscheme, 'flatline')
  else
    local ok = pcall(vim.cmd.colorscheme, s.theme)
    if not ok then pcall(vim.cmd.colorscheme, 'flatline') end
  end
end

function M.set(key, value)
  if not valid(key, value) then return false end
  M.values[key] = value
  M.save()
  M.apply()
  return true
end

function M.reset()
  M.values = copy(M.defaults)
  M.save()
  M.apply()
end

M.load()

return M
