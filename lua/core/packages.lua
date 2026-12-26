-- Detecta dependencias faltantes y muestra un modal al iniciar si el
-- entorno no tiene Node/npm, LSPs o binarios requeridos.

local M = {}

local NODE_MIN = 22
local NPM_MIN = 10
local DOWNLOAD_URL = 'https://nodejs.org/en/download'

M.npm_tools = {
  { name = 'typescript', bin = 'tsc', pkg = 'typescript@6.0.2' },
  { name = 'ts_ls', bin = 'typescript-language-server', pkg = 'typescript-language-server@6.1.0' },
  { name = 'jsonls', bin = 'vscode-json-language-server', pkg = 'vscode-langservers-extracted@4.10.0' },
  { name = 'html', bin = 'vscode-html-language-server', pkg = 'vscode-langservers-extracted@4.10.0' },
  { name = 'cssls', bin = 'vscode-css-language-server', pkg = 'vscode-langservers-extracted@4.10.0' },
  { name = 'emmet', bin = 'emmet-language-server', pkg = '@olrtg/emmet-language-server@2.8.0' },
  { name = 'bashls', bin = 'bash-language-server', pkg = 'bash-language-server@5.8.1' },
  { name = 'yamlls', bin = 'yaml-language-server', pkg = 'yaml-language-server@2.0.0' },
}

M.python_tools = {
  { name = 'pyright', bin = 'pyright-langserver', pkg = 'pyright==1.1.414' },
  { name = 'ruff', bin = 'ruff', pkg = 'ruff==0.17.8' },
}

M.standalone = {
  { name = 'taplo', bin = 'taplo' },
  { name = 'tree-sitter', bin = 'tree-sitter' },
  { name = 'lua_ls', bin = 'lua-language-server' },
}

M.system_bins = { 'git', 'fzf', 'rg', 'python3' }

local function luals_path()
  local bundled = vim.fn.stdpath('config') .. '/bin/lua-language-server/bin/lua-language-server'
  if vim.fn.executable(bundled) == 1 then
    return bundled
  end
  return 'lua-language-server'
end

function M.bin_path(bin)
  if bin == 'lua-language-server' then
    return luals_path()
  end
  return bin
end

function M.has_bin(bin)
  return vim.fn.executable(M.bin_path(bin)) == 1
end

local function version_of(bin)
  if not M.has_bin(bin) then return nil end
  local r = vim.system({ M.bin_path(bin), '--version' }, { text = true, timeout = 3000 }):wait()
  if r.code ~= 0 then return nil end
  local out = vim.trim((r.stdout or '') .. ' ' .. (r.stderr or ''))
  return out:match('v?(%d+%.%d+%.%d+)') or out:match('v?(%d+%.%d+)')
end

local function major_of(version)
  return version and tonumber(version:match('^(%d+)')) or nil
end

local function add_issue(issues, group, name, detail, how)
  issues[#issues + 1] = { group = group, name = name, detail = detail, how = how }
end

-- Lista de faltantes: cada item tiene group, name, detail y how.
function M.issues()
  local issues = {}

  local node_v = version_of('node')
  local node_major = major_of(node_v)
  if not node_v then
    add_issue(issues, 'Node.js', 'Node.js',
      'no instalado — requiere >=' .. NODE_MIN .. ' (recomendado v24 LTS)',
      'descargar de ' .. DOWNLOAD_URL)
  elseif node_major < NODE_MIN then
    add_issue(issues, 'Node.js', 'Node.js',
      'v' .. node_v .. ' instalado — requiere >=' .. NODE_MIN .. ' (recomendado v24 LTS)',
      'actualizar desde ' .. DOWNLOAD_URL)
  end

  local npm_v = version_of('npm')
  local npm_major = major_of(npm_v)
  if not npm_v then
    add_issue(issues, 'npm', 'npm',
      'no instalado — requiere >=' .. NPM_MIN .. ' (viene con Node.js)',
      'se instala junto con Node.js: ' .. DOWNLOAD_URL)
  elseif npm_major < NPM_MIN then
    add_issue(issues, 'npm', 'npm',
      'v' .. npm_v .. ' instalado — requiere >=' .. NPM_MIN .. ' (viene con Node.js)',
      'actualizar Node.js/npm: ' .. DOWNLOAD_URL)
  end

  local missing_npm = {}
  for _, t in ipairs(M.npm_tools) do
    if not M.has_bin(t.bin) then missing_npm[#missing_npm + 1] = t end
  end
  for _, t in ipairs(missing_npm) do
    add_issue(issues, 'Paquetes NPM', t.name .. ' (' .. t.bin .. ')',
      'falta ' .. t.pkg, 'con node/npm: :MyNvim install (npm install -g --prefix ~/.npm-global)')
  end

  for _, t in ipairs(M.python_tools) do
    if not M.has_bin(t.bin) then
      add_issue(issues, 'Python', t.name .. ' (' .. t.bin .. ')',
        'falta ' .. t.pkg, 'con uv/pip: :MyNvim install')
    end
  end

  for _, t in ipairs(M.standalone) do
    if not M.has_bin(t.bin) then
      add_issue(issues, 'Herramientas', t.name, 'falta el binario ' .. t.bin,
        'reinstalar con install.sh')
    end
  end

  for _, b in ipairs(M.system_bins) do
    if not M.has_bin(b) then
      add_issue(issues, 'Sistema', b, 'falta el binario ' .. b,
        'instalar con el gestor de paquetes del sistema')
    end
  end

  return issues
end

function M.missing()
  local names = {}
  for _, it in ipairs(M.issues()) do names[#names + 1] = it.name end
  return names
end

function M.modal_lines(issues)
  local lines = {
    'Su experiencia puede verse afectada por la falta de paquetes NPM',
    'y herramientas LSP.',
    '',
    string.format('Faltan %d dependencia(s):', #issues),
  }
  local last_group = nil
  local seen = {}
  for _, it in ipairs(issues) do
    if it.group == 'Paquetes NPM' or it.group == 'Python' then
      if not seen[it.group] then
        seen[it.group] = true
        local count = 0
        for _, j in ipairs(issues) do
          if j.group == it.group then count = count + 1 end
        end
        lines[#lines + 1] = string.format('  %s (%d):', it.group, count)
      end
      lines[#lines + 1] = string.format('    - %s: %s', it.name, it.detail)
      lines[#lines + 1] = '        ' .. it.how
      last_group = it.group
    elseif it.group ~= last_group then
      lines[#lines + 1] = string.format('  %s: %s', it.name, it.detail)
      lines[#lines + 1] = '      cómo: ' .. it.how
      last_group = it.name
    else
      lines[#lines + 1] = string.format('  %s: %s', it.name, it.detail)
      lines[#lines + 1] = '      cómo: ' .. it.how
    end
  end
  lines[#lines + 1] = ''
  lines[#lines + 1] = 'Para instalar lo que permita tu node/npm/uv/pip: :MyNvim install'
  lines[#lines + 1] = 'q: cerrar'
  return lines
end

local function setup_hl()
  vim.api.nvim_set_hl(0, 'MyNvimPackagesTitle', { link = 'Title' })
  vim.api.nvim_set_hl(0, 'MyNvimPackagesText', { link = 'Normal' })
  vim.api.nvim_set_hl(0, 'MyNvimPackagesWarn', { link = 'DiagnosticWarn' })
  vim.api.nvim_set_hl(0, 'MyNvimPackagesHint', { link = 'Comment' })
end

function M.open(issues)
  issues = issues or M.issues()
  if #issues == 0 then return nil end
  setup_hl()
  local lines = M.modal_lines(issues)
  local maxw = 0
  for _, l in ipairs(lines) do
    maxw = math.max(maxw, vim.fn.strdisplaywidth(l))
  end
  local width = math.max(20, math.min(maxw + 2, vim.o.columns - 4))
  local max_h = math.max(4, vim.o.lines - vim.o.cmdheight - 4)
  local height = math.max(1, math.min(#lines, max_h))

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = 'mynvim_packages'

  local width_c = math.max(1, vim.o.columns - 4)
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
    title = ' my-nvim · dependencias faltantes ',
  })
  vim.wo[win].wrap = true
  vim.wo[win].linebreak = true
  vim.wo[win].cursorline = false
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].signcolumn = 'no'
  vim.wo[win].foldcolumn = '0'

  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false

  local ns = vim.api.nvim_create_namespace('mynvim_packages')
  for i, l in ipairs(lines) do
    local hl = 'MyNvimPackagesText'
    if i <= 2 then
      hl = 'MyNvimPackagesWarn'
    elseif l:match('^q:') or l:match('^Para instalar') or l:match('^%s+cómo:') or l:match('^%s+%s+%s+%s') then
      hl = 'MyNvimPackagesHint'
    end
    vim.api.nvim_buf_add_highlight(buf, ns, hl, i - 1, 0, -1)
  end

  local function close()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end

  local opts = { buffer = buf, nowait = true, silent = true }
  vim.keymap.set('n', 'q', close, opts)
  vim.keymap.set('n', '<Esc>', close, opts)
  return win, buf, width_c
end

function M.check_and_show()
  local issues = M.issues()
  if #issues == 0 then return false end
  if #vim.api.nvim_list_uis() == 0 then return false end
  M.open(issues)
  return true
end

vim.api.nvim_create_autocmd('VimEnter', {
  once = true,
  callback = function()
    vim.schedule(function()
      require('core.packages').check_and_show()
    end)
  end,
})

return M
