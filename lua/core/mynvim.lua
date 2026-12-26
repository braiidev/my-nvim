-- Comando `:MyNvim`: gestor/asistente de la config (status, restart, update,
-- health y, en átomos siguientes, config, welcome y uninstall).

local M = {}

local function git(args)
  local r = vim.system({ 'git', '-C', vim.fn.stdpath('config'), unpack(args) }, { text = true }):wait()
  if r.code ~= 0 then return nil end
  return vim.trim(r.stdout or '')
end

local function count_dirs(path)
  local n = 0
  local handle = vim.uv.fs_scandir(path)
  if not handle then return 0 end
  while true do
    local name, typ = vim.uv.fs_scandir_next(handle)
    if not name then break end
    if typ == 'directory' or typ == 'link' then n = n + 1 end
  end
  return n
end

local function count_files(path, ext)
  local n = 0
  local handle = vim.uv.fs_scandir(path)
  if not handle then return 0 end
  while true do
    local name = vim.uv.fs_scandir_next(handle)
    if not name then break end
    if not ext or name:sub(-#ext) == ext then n = n + 1 end
  end
  return n
end

local function plugins_count()
  return count_dirs(vim.fn.stdpath('data') .. '/site/pack/core/opt')
end

local function parsers_count()
  return count_files(vim.fn.stdpath('data') .. '/site/parser', '.so')
end

local function luals_path()
  local bundled = vim.fn.stdpath('config') .. '/bin/lua-language-server/bin/lua-language-server'
  if vim.fn.executable(bundled) == 1 then return bundled end
  return 'lua-language-server'
end

local LSP_BINS = {
  { 'pyright', 'pyright-langserver' },
  { 'ruff', 'ruff' },
  { 'lua_ls', 'lua-language-server' },
  { 'ts_ls', 'typescript-language-server' },
  { 'jsonls', 'vscode-json-language-server' },
  { 'html', 'vscode-html-language-server' },
  { 'cssls', 'vscode-css-language-server' },
  { 'emmet', 'emmet-language-server' },
  { 'yamlls', 'yaml-language-server' },
  { 'bashls', 'bash-language-server' },
  { 'taplo', 'taplo' },
}

local function bin_ok(name)
  if name == 'lua-language-server' then
    return vim.fn.executable(luals_path()) == 1
  end
  return vim.fn.executable(name) == 1
end

function M.status_lines()
  local update = require('core.update')
  local head = git({ 'rev-parse', '--short', 'HEAD' }) or '?'
  local branch = git({ 'rev-parse', '--abbrev-ref', 'HEAD' }) or '?'
  local dirty = git({ 'status', '--porcelain' })
  local estado = dirty == nil and '?' or (dirty == '' and 'limpio' or 'con cambios locales')
  local avail = update.available or 0
  local upd = avail > 0
    and string.format('%d commit(s) disponible(s) — :MyNvim update', avail)
    or 'sin actualizaciones pendientes'
  return {
    'my-nvim status',
    '  config:  ' .. vim.fn.stdpath('config'),
    '  HEAD:    ' .. head .. ' (' .. branch .. ', ' .. estado .. ')',
    '  update:  ' .. upd,
    '  plugins: ' .. plugins_count() .. ' instalados',
    '  parsers: ' .. parsers_count() .. ' instalados',
    '  welcome: ' .. (require('core.settings').get('welcome') and 'on' or 'off'),
  }
end

function M.health_lines()
  local lines = { 'my-nvim health' }
  local v = vim.version()
  local ok_nvim = v.major > 0 or (v.major == 0 and v.minor >= 12)
  lines[#lines + 1] = string.format('  [%s] nvim %d.%d.%d (requiere >= 0.12)',
    ok_nvim and 'OK' or 'FAIL', v.major, v.minor, v.patch)
  for _, bin in ipairs({ 'git', 'fzf', 'rg', 'node', 'npm', 'python3' }) do
    lines[#lines + 1] = string.format('  [%s] %s', bin_ok(bin) and 'OK' or 'FAIL', bin)
  end
  for _, item in ipairs(LSP_BINS) do
    lines[#lines + 1] = string.format('  [%s] LSP %s (%s)',
      bin_ok(item[2]) and 'OK' or 'FAIL', item[1], item[2])
  end
  lines[#lines + 1] = string.format('  [%s] plugins: %d', plugins_count() > 0 and 'OK' or 'FAIL', plugins_count())
  lines[#lines + 1] = string.format('  [%s] parsers: %d', parsers_count() > 0 and 'OK' or 'FAIL', parsers_count())
  local dirty = git({ 'status', '--porcelain' })
  local ok_repo = dirty ~= nil
  lines[#lines + 1] = string.format('  [%s] config es repo git%s', ok_repo and 'OK' or 'FAIL',
    ok_repo and (dirty == '' and ' (limpio)' or ' (con cambios locales)') or '')
  return lines
end

local function notify_lines(lines)
  vim.notify(table.concat(lines, '\n'), vim.log.levels.INFO)
end

function M.status()
  notify_lines(M.status_lines())
end

function M.health()
  notify_lines(M.health_lines())
end

function M.restart()
  vim.cmd('restart')
end

function M.update()
  return require('core.update').update()
end

function M.install(args, opts)
  return require('core.install').install(args, opts)
end

function M.config(args)
  local sub = args[1]
  if sub == 'dir' then
    vim.cmd('Explore ' .. vim.fn.fnameescape(vim.fn.stdpath('config')))
    return
  end
  require('core.config_ui').open()
end

function M.welcome(args)
  local settings = require('core.settings')
  local arg = args[1]
  local current = settings.get('welcome')
  local new
  if arg == nil or arg == 'toggle' then
    new = not current
  elseif arg == 'on' then
    new = true
  elseif arg == 'off' then
    new = false
  else
    vim.notify('MyNvim welcome: usá on, off o toggle', vim.log.levels.ERROR)
    return false
  end
  settings.set('welcome', new)
  vim.notify('Bienvenida: ' .. (new and 'on' or 'off'), vim.log.levels.INFO)
  return true
end

-- El manifiesto lo escribe install.sh: solo contiene rutas que el instalador
-- creó/instaló. Uninstall nunca deduce rutas por su cuenta, así no toca
-- herramientas, historial ni caché preexistentes del usuario.
local function manifest_path()
  local state_base = vim.fn.fnamemodify(vim.fn.stdpath('state'), ':h')
  return state_base .. '/my-nvim/installed.list'
end

local function safe_path(p)
  if type(p) ~= 'string' or p == '' or p:sub(1, 1) ~= '/' then return false end
  if p == '/' or p:find('/%.%./') or p:find('/%.%.$') then return false end
  local home = vim.env.HOME or vim.fn.expand('~')
  if p == home or p == home .. '/' then return false end
  local state_base = vim.fn.fnamemodify(vim.fn.stdpath('state'), ':h')
  if p == state_base then return false end
  return true
end

local function read_manifest(path)
  if vim.fn.filereadable(path) ~= 1 then return nil end
  local out, seen = {}, {}
  for _, line in ipairs(vim.fn.readfile(path)) do
    line = vim.trim(line)
    if line ~= '' and safe_path(line) and not seen[line] then
      seen[line] = true
      out[#out + 1] = line
    end
  end
  return out
end

local function remove_path(path)
  local st = vim.uv.fs_lstat(path)
  if not st then return false end
  if st.type == 'directory' then
    vim.fn.delete(path, 'rf')
  else
    vim.uv.fs_unlink(path)
  end
  return true
end

local function remove_manifest(mpath)
  vim.uv.fs_unlink(mpath)
  local dir = mpath:match('^(.*)/[^/]+$')
  if dir and vim.uv.fs_scandir(dir) then
    local handle = vim.uv.fs_scandir(dir)
    if handle and vim.uv.fs_scandir_next(handle) == nil then
      vim.uv.fs_rmdir(dir)
    end
  end
end

function M.uninstall(args, opts)
  opts = opts or {}
  local yes = args and args[1] == '--yes'
  local mpath = manifest_path()
  local paths = read_manifest(mpath)
  if paths == nil then
    vim.notify('No hay registro de instalación de my-nvim (' .. mpath
      .. '). No borro nada para no tocar archivos que ya tenías.', vim.log.levels.INFO)
    return false
  end
  local existing = {}
  for _, p in ipairs(paths) do
    if vim.uv.fs_lstat(p) then existing[#existing + 1] = p end
  end
  if #existing == 0 then
    remove_manifest(mpath)
    vim.notify('No hay nada instalado por my-nvim para borrar.', vim.log.levels.INFO)
    return true
  end
  if not yes then
    local confirm = opts.confirm or function()
      return vim.fn.input('Se borrará SOLO lo instalado por my-nvim:\n  '
        .. table.concat(existing, '\n  ')
        .. '\nEscribí "uninstall" para confirmar: ')
    end
    if confirm() ~= 'uninstall' then
      vim.notify('Uninstall cancelado.', vim.log.levels.INFO)
      return false
    end
  end
  local removed = {}
  for _, p in ipairs(existing) do
    local ok, err = pcall(remove_path, p)
    if ok then
      removed[#removed + 1] = p
    else
      vim.notify('No se pudo borrar ' .. p .. ': ' .. tostring(err), vim.log.levels.ERROR)
    end
  end
  remove_manifest(mpath)
  vim.notify('my-nvim desinstalado. Eliminado:\n  ' .. table.concat(removed, '\n  ')
    .. '\nNo se desinstalaron paquetes del sistema (apt/apk/pkg).', vim.log.levels.INFO)
  if opts.quit ~= false then
    local state = vim.fn.stdpath('state')
    local state_removed = false
    for _, p in ipairs(removed) do
      if p == state then state_removed = true end
    end
    if state_removed then
      -- Nvim recrea state/ (shada, logs) al salir: limpiarlo después de que termine.
      local quoted = "'" .. state:gsub("'", "'\\''") .. "'"
      local obj = vim.system({ 'sh', '-c', 'sleep 0.5; rm -rf -- ' .. quoted },
        { detach = true, stdout = false, stderr = false, stdin = false })
      if obj and obj._state and obj._state.handle then
        pcall(function() obj._state.handle:unref() end)
      end
    end
    vim.cmd('qa!')
  end
  return true
end

M.subcommands = {
  status = { fn = M.status, desc = 'Resumen de la config' },
  config = { fn = M.config, desc = 'Panel de configuración' },
  restart = { fn = M.restart, desc = 'Reiniciar Neovim (:restart)' },
  update = { fn = M.update, desc = 'Actualizar my-nvim y reiniciar' },
  install = { fn = M.install, desc = 'Instalar dependencias faltantes (npm/uv/pip)' },
  health = { fn = M.health, desc = 'Chequeos de entorno y LSP' },
  welcome = { fn = M.welcome, desc = 'Bienvenida: on/off/toggle' },
  uninstall = { fn = M.uninstall, desc = 'Desinstalar todo (--yes)' },
}

function M.run(args)
  local sub = args[1] or 'status'
  local entry = M.subcommands[sub]
  if not entry then
    local names = {}
    for name in pairs(M.subcommands) do names[#names + 1] = name end
    table.sort(names)
    vim.notify('MyNvim: subcomando desconocido "' .. sub .. '". Usá: ' .. table.concat(names, ', '),
      vim.log.levels.ERROR)
    return false
  end
  entry.fn(unpack(args, 2))
  return true
end

vim.api.nvim_create_user_command('MyNvim', function(opts)
  M.run(opts.fargs)
end, {
  nargs = '*',
  complete = function(arglead)
    local items = {}
    for name in pairs(M.subcommands) do
      if name:sub(1, #arglead) == arglead then items[#items + 1] = name end
    end
    table.sort(items)
    return items
  end,
  desc = 'Gestor de my-nvim (status, config, restart, update, install, health, welcome, uninstall)',
})

return M
