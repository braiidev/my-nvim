-- `:MyNvim install`: instala dependencias faltantes solo con gestores que ya
-- existen (node/npm, uv, pip). No instala Node/npm ni usa sudo.

local packages = require('core.packages')
local M = {}

local NODE_URL = 'https://nodejs.org/en/download'

local NPM_BINS = {
  ['typescript'] = { 'tsc', 'tsserver' },
  ['typescript-language-server'] = { 'typescript-language-server' },
  ['vscode-langservers-extracted'] = {
    'vscode-html-language-server',
    'vscode-css-language-server',
    'vscode-json-language-server',
  },
  ['@olrtg/emmet-language-server'] = { 'emmet-language-server' },
  ['bash-language-server'] = { 'bash-language-server' },
  ['yaml-language-server'] = { 'yaml-language-server' },
}

local UV_BINS = {
  pyright = { 'pyright', 'pyright-langserver', 'pyright-python', 'pyright-python-langserver' },
  ruff = { 'ruff' },
}

local function home()
  return vim.env.HOME or vim.fn.expand('~')
end

local function exists(path)
  return vim.uv.fs_lstat(path) ~= nil
end

local function manifest_path()
  local state_base = vim.fn.fnamemodify(vim.fn.stdpath('state'), ':h')
  return state_base .. '/my-nvim/installed.list'
end

function M.manifest_add(path)
  if not path or path == '' then return end
  local mpath = manifest_path()
  local dir = vim.fn.fnamemodify(mpath, ':h')
  pcall(vim.fn.mkdir, dir, 'p')
  if vim.fn.filereadable(mpath) == 1 then
    for _, line in ipairs(vim.fn.readfile(mpath)) do
      if line == path then return end
    end
  end
  local f = io.open(mpath, 'a')
  if f then
    f:write(path .. '\n')
    f:close()
  end
end

local function record_if_new(path, was_present)
  if not was_present and exists(path) then
    M.manifest_add(path)
  end
end

local function bin(name)
  local p = vim.fn.exepath(name)
  if p == nil or p == '' then return name end
  return p
end

local function run(cmd, opts)
  opts = opts or {}
  opts.text = true
  local r = vim.system(cmd, opts):wait()
  if r.code ~= 0 then
    local detail = vim.trim((r.stderr or '') .. ' ' .. (r.stdout or ''))
    return false, detail
  end
  return true, vim.trim((r.stdout or '') .. ' ' .. (r.stderr or ''))
end

local function pkg_name(spec)
  return spec:match('^(@?[^@]+)')
end

local function install_npm(missing, installed)
  local specs, seen = {}, {}
  for _, t in ipairs(missing) do
    if not seen[t.pkg] then
      seen[t.pkg] = true
      specs[#specs + 1] = t.pkg
    end
  end
  local h = home()
  local prefix = h .. '/.npm-global'
  local prefix_before = exists(prefix)
  local before = {}
  for _, spec in ipairs(specs) do
    local name = pkg_name(spec)
    local pkgdir = prefix .. '/lib/node_modules/' .. name
    before[#before + 1] = { pkgdir, exists(pkgdir) }
    for _, b in ipairs(NPM_BINS[name] or {}) do
      local bp = prefix .. '/bin/' .. b
      before[#before + 1] = { bp, exists(bp) }
    end
  end
  vim.notify('Instalando paquetes NPM faltantes: ' .. table.concat(specs, ', '), vim.log.levels.INFO)
  local ok, detail = run({ bin('npm'), 'install', '-g', '--prefix', prefix, unpack(specs) },
    { cwd = h, timeout = 300000 })
  if not ok then
    vim.notify('No se pudieron instalar los paquetes NPM: ' .. detail, vim.log.levels.ERROR)
    return false
  end
  if not prefix_before then
    record_if_new(prefix, false)
  else
    for _, item in ipairs(before) do
      record_if_new(item[1], item[2])
    end
  end
  for _, spec in ipairs(specs) do
    installed[#installed + 1] = spec
  end
  return true
end

local function install_uv(missing, installed)
  local h = home()
  local local_bin = h .. '/.local/bin'
  local before = {}
  for _, t in ipairs(missing) do
    local tool = t.pkg:match('^([^=<>~]+)')
    local tooldir = h .. '/.local/share/uv/tools/' .. tool
    before[#before + 1] = { tooldir, exists(tooldir) }
    for _, b in ipairs(UV_BINS[tool] or {}) do
      local bp = local_bin .. '/' .. b
      before[#before + 1] = { bp, exists(bp) }
    end
  end
  for _, t in ipairs(missing) do
    vim.notify('Instalando ' .. t.pkg .. ' con uv...', vim.log.levels.INFO)
    local ok, detail = run({ bin('uv'), 'tool', 'install', '--force', t.pkg }, {
      cwd = h,
      timeout = 300000,
      env = { UV_TOOL_BIN_DIR = local_bin },
    })
    if not ok then
      vim.notify('No se pudo instalar ' .. t.pkg .. ' con uv: ' .. detail, vim.log.levels.ERROR)
      return false
    end
    installed[#installed + 1] = t.pkg
  end
  for _, item in ipairs(before) do
    record_if_new(item[1], item[2])
  end
  return true
end

local function pip_cmd()
  if vim.fn.executable('pip') == 1 then return bin('pip') end
  if vim.fn.executable('pip3') == 1 then return bin('pip3') end
  return nil
end

local function install_pip(missing, installed)
  local h = home()
  local local_bin = h .. '/.local/bin'
  local specs = {}
  local before = {}
  local before_site = {}
  for _, t in ipairs(missing) do
    specs[#specs + 1] = t.pkg
    local tool = t.pkg:match('^([^=<>~]+)')
    for _, b in ipairs(UV_BINS[tool] or {}) do
      local bp = local_bin .. '/' .. b
      before[#before + 1] = { bp, exists(bp) }
    end
    for _, pat in ipairs({
      h .. '/.local/lib/python*/site-packages/' .. tool,
      h .. '/.local/lib/python*/site-packages/' .. tool .. '-*',
    }) do
      for _, p in ipairs(vim.fn.glob(pat, false, true)) do
        before_site[p] = true
      end
    end
  end
  vim.notify('Instalando ' .. table.concat(specs, ', ') .. ' con pip...', vim.log.levels.INFO)
  local ok, detail = run({ pip_cmd(), 'install', '--user', unpack(specs) },
    { cwd = h, timeout = 300000 })
  if not ok then
    vim.notify('No se pudieron instalar los paquetes Python: ' .. detail, vim.log.levels.ERROR)
    return false
  end
  for _, item in ipairs(before) do
    record_if_new(item[1], item[2])
  end
  -- Registrar solo site-packages nuevos (no los que ya existían).
  for _, t in ipairs(missing) do
    local tool = t.pkg:match('^([^=<>~]+)')
    for _, pat in ipairs({
      h .. '/.local/lib/python*/site-packages/' .. tool,
      h .. '/.local/lib/python*/site-packages/' .. tool .. '-*',
    }) do
      for _, p in ipairs(vim.fn.glob(pat, false, true)) do
        if not before_site[p] then M.manifest_add(p) end
      end
    end
  end
  for _, t in ipairs(missing) do
    installed[#installed + 1] = t.pkg
  end
  return true
end

function M.install(args, opts)
  opts = opts or {}
  local issues = packages.issues()
  if #issues == 0 then
    vim.notify('Todas las dependencias de my-nvim están instaladas.', vim.log.levels.INFO)
    return true
  end

  local missing_npm, missing_py = {}, {}
  for _, t in ipairs(packages.npm_tools) do
    if not packages.has_bin(t.bin) then missing_npm[#missing_npm + 1] = t end
  end
  for _, t in ipairs(packages.python_tools) do
    if not packages.has_bin(t.bin) then missing_py[#missing_py + 1] = t end
  end

  local installed, pending = {}, {}
  local has_node = vim.fn.executable('node') == 1
  local has_npm = vim.fn.executable('npm') == 1
  local has_uv = vim.fn.executable('uv') == 1
  local has_pip = pip_cmd() ~= nil

  if #missing_npm > 0 then
    if has_node and has_npm then
      install_npm(missing_npm, installed)
    else
      local names = {}
      for _, t in ipairs(missing_npm) do names[#names + 1] = t.name end
      pending[#pending + 1] = string.format(
        'Faltan Node.js/npm para %d paquete(s) NPM (%s). Instalá Node.js >=22 LTS desde %s y volvé a correr :MyNvim install.',
        #missing_npm, table.concat(names, ', '), NODE_URL)
    end
  end

  if #missing_py > 0 then
    if has_uv then
      install_uv(missing_py, installed)
    elseif has_pip then
      install_pip(missing_py, installed)
    else
      local names = {}
      for _, t in ipairs(missing_py) do names[#names + 1] = t.name end
      pending[#pending + 1] = string.format(
        'Faltan uv/pip para %d herramienta(s) Python (%s). Instalá uv o pip y volvé a correr :MyNvim install.',
        #missing_py, table.concat(names, ', '))
    end
  end

  if #missing_npm > 0 and (not has_node or not has_npm) and has_uv then
    -- uv/pip no reemplazan a Node/npm; no hay acción extra.
  end

  for _, it in ipairs(issues) do
    if it.group == 'Herramientas' then
      pending[#pending + 1] = it.name .. ': reinstalar con install.sh'
    elseif it.group == 'Sistema' then
      pending[#pending + 1] = it.name .. ': instalar con el gestor del sistema'
    elseif it.group == 'Node.js' or it.group == 'npm' then
      local already = false
      for _, p in ipairs(pending) do
        if p:find('Node.js', 1, true) then already = true break end
      end
      if not already then
        pending[#pending + 1] = it.name .. ': ' .. it.detail .. ' — ' .. it.how
      end
    end
  end

  local lines = { 'my-nvim install' }
  if #installed > 0 then
    lines[#lines + 1] = 'Instalados: ' .. table.concat(installed, ', ')
  end
  if #pending > 0 then
    lines[#lines + 1] = 'Pendientes:'
    for _, p in ipairs(pending) do lines[#lines + 1] = '  - ' .. p end
  end
  if #installed == 0 and #pending == 0 then
    lines[#lines + 1] = 'No había nada para instalar con los gestores disponibles.'
  end
  vim.notify(table.concat(lines, '\n'), #installed > 0 and vim.log.levels.INFO or vim.log.levels.WARN)
  if opts.quit then vim.cmd('qa!') end
  return #installed > 0
end

return M
