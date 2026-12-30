-- Tabline nativa de buffers estilo VSCode: un tab por buffer listado,
-- activo resaltado, contador de buffers y clicks para activar/cerrar.

local M = {}

local function esc(text)
  return text:gsub('%%', '%%%%')
end

local function label(bufnr)
  local name = vim.api.nvim_buf_get_name(bufnr)
  local text
  if name == '' then
    text = '[sin nombre]'
  else
    text = vim.fn.fnamemodify(name, ':t')
    if text == '' then
      text = vim.fn.fnamemodify(name, ':h:t')
    end
  end
  if vim.bo[bufnr].modified then
    text = text .. ' [+]'
  end
  return esc(text)
end

function M.draw()
  local cur = vim.api.nvim_get_current_buf()
  local bufs = {}
  for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
    if vim.api.nvim_buf_is_valid(info.bufnr) then
      bufs[#bufs + 1] = info.bufnr
    end
  end
  table.sort(bufs)
  local parts = {}
  for _, b in ipairs(bufs) do
    local hl = b == cur and '%#TabLineSel#' or '%#TabLine#'
    parts[#parts + 1] = hl
    parts[#parts + 1] = string.format('%%%d@MyNvimTabClick@ %s %%X', b, label(b))
    parts[#parts + 1] = hl
    parts[#parts + 1] = string.format('%%%d@MyNvimTabClose@ × %%X', b)
    parts[#parts + 1] = '%#TabLineFill# '
  end
  local n = #bufs
  parts[#parts + 1] = '%=%#TabLineFill# ' .. n .. (n == 1 and ' buffer ' or ' buffers ')
  return table.concat(parts)
end

function M.click(bufnr, clicks, button)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  if button == 'm' then
    require('core.buffer').close(bufnr, false)
    return
  end
  require('core.buffer').switch_to(bufnr)
end

function M.close(bufnr, clicks, button)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  require('core.buffer').close(bufnr, false)
end

function _G.MyNvimTabClick(bufnr, clicks, button)
  M.click(tonumber(bufnr), clicks, button)
end

function _G.MyNvimTabClose(bufnr, clicks, button)
  M.close(tonumber(bufnr), clicks, button)
end

local group = vim.api.nvim_create_augroup('MyNvimTabline', { clear = true })
local ok_cmd = vim.fn.exists(':redrawtabline') == 2
vim.api.nvim_create_autocmd(
  { 'BufAdd', 'BufDelete', 'BufWipeout', 'BufEnter', 'BufLeave', 'BufWritePost', 'TextChanged', 'TextChangedI', 'InsertLeave' },
  {
    group = group,
    callback = function()
      if ok_cmd then
        pcall(vim.cmd, 'redrawtabline')
      end
    end,
  }
)

return M
