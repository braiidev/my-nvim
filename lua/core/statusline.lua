-- Statusline nativo (A2.3): skeleton funcional, sin estilos todavía.
-- Los colores se agregan después en colors/flatline.lua sin tocar draw().
-- Git: branch y estado del archivo vía jobstart async (sin plugin).

local M = {}

local git = { branch = '', status = '' }
local jobs = {}

local function run_git(args, on_done)
  local handle = vim.fn.jobstart({ 'git', '-C', vim.fn.getcwd(), unpack(args) }, {
    stdout_buffered = true,
    on_stdout = function(_, lines)
      on_done(vim.trim(table.concat(lines, '\n')))
    end,
  })
  if handle > 0 then
    jobs[handle] = true
  end
end

function M.refresh()
  for handle in pairs(jobs) do
    vim.fn.jobstop(handle)
    jobs[handle] = nil
  end
  git.branch, git.status = '', ''

  local bufnr = vim.api.nvim_get_current_buf()
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == '' or vim.bo[bufnr].buftype ~= '' then
    return
  end

  run_git({ 'rev-parse', '--abbrev-ref', 'HEAD' }, function(out)
    git.branch = (out ~= '' and out ~= 'HEAD') and out or ''
  end)
  run_git({ 'status', '--porcelain', '--', name }, function(out)
    local code = out:sub(1, 1)
    git.status = (code ~= '' and code ~= ' ') and (' [' .. code .. ']') or ''
  end)
end

local modos = {
  n = 'NORMAL', i = 'INSERT', v = 'VISUAL', V = 'V-LINE',
  ['\22'] = 'V-BLOCK', c = 'COMANDO', t = 'TERMINAL', R = 'REPLACE',
}

local function diagnosticos(bufnr)
  local d = vim.diagnostic.get(bufnr)
  local e = vim.tbl_filter(function(x) return x.severity == vim.diagnostic.severity.ERROR end, d)
  local w = vim.tbl_filter(function(x) return x.severity == vim.diagnostic.severity.WARN end, d)
  if #e == 0 and #w == 0 then return '' end
  return string.format(' E:%d W:%d', #e, #w)
end

local function lsp(bufnr)
  local clients = vim.lsp.get_clients({ bufnr = bufnr })
  if #clients == 0 then return '' end
  local nombres = vim.tbl_map(function(c) return c.name end, clients)
  return ' LSP:' .. table.concat(nombres, ',')
end

function M.draw()
  local bufnr = vim.api.nvim_get_current_buf()
  local name = vim.api.nvim_buf_get_name(bufnr)
  local archivo = name == '' and '[sin nombre]' or vim.fn.fnamemodify(name, ':.')
  local left = string.format(' %s  %s%s%s%s',
    modos[vim.api.nvim_get_mode().mode] or vim.api.nvim_get_mode().mode:upper(),
    archivo,
    vim.bo[bufnr].modified and '[+]' or '',
    vim.bo[bufnr].readonly and '[RO]' or '',
    vim.bo[bufnr].filetype ~= '' and ' ' .. vim.bo[bufnr].filetype or '')
  local cursor = vim.api.nvim_win_get_cursor(0)
  local pct = math.floor(cursor[1] / math.max(1, vim.fn.line('$')) * 100)
  local right = string.format('%s%s%s%s%s  %d:%d  %d%%%% ',
    require('core.update').indicator(),
    git.branch ~= '' and (' git:' .. git.branch) or '',
    git.status,
    diagnosticos(bufnr),
    lsp(bufnr),
    cursor[1], cursor[2] + 1, pct)
  return left .. '%=' .. right
end

vim.api.nvim_create_autocmd({ 'BufEnter', 'BufWritePost', 'DirChanged' }, {
  callback = M.refresh,
})

return M
