-- Cierre de buffers: borra solo el buffer objetivo sin cerrar ventanas ni otros
-- buffers. Si está modificado avisa, salvo force=true.

local M = {}

local function listed_buffers()
  local out = {}
  for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
    if vim.api.nvim_buf_is_valid(info.bufnr) then
      out[#out + 1] = info.bufnr
    end
  end
  table.sort(out)
  return out
end

local function pick_replacement(target)
  local alt = vim.fn.bufnr('#')
  if
    alt > 0
    and alt ~= target
    and vim.api.nvim_buf_is_valid(alt)
    and vim.bo[alt].buflisted
  then
    return alt
  end
  for _, b in ipairs(listed_buffers()) do
    if b ~= target then
      return b
    end
  end
  return nil
end

function M.close(bufnr, force)
  if bufnr == nil or bufnr == 0 then
    bufnr = vim.api.nvim_get_current_buf()
  end
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return false
  end
  if vim.bo[bufnr].modified and not force then
    vim.notify('Buffer con cambios sin guardar (usá ,bX para forzar)', vim.log.levels.WARN, { title = 'Buffers' })
    return false
  end
  local wins = vim.fn.win_findbuf(bufnr)
  local rep
  for _, w in ipairs(wins) do
    if vim.api.nvim_win_is_valid(w) then
      if not rep then
        rep = pick_replacement(bufnr)
        if not rep then
          rep = vim.api.nvim_create_buf(true, false)
        end
      end
      local ok, err = pcall(vim.api.nvim_win_set_buf, w, rep)
      if not ok then
        vim.notify('No se pudo cerrar el buffer: ' .. tostring(err), vim.log.levels.ERROR, { title = 'Buffers' })
        return false
      end
    end
  end
  local ok, err = pcall(vim.api.nvim_buf_delete, bufnr, { force = force })
  if not ok then
    vim.notify('No se pudo cerrar el buffer: ' .. tostring(err), vim.log.levels.ERROR, { title = 'Buffers' })
    return false
  end
  return true
end

function M.switch_to(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return false
  end
  local current = vim.api.nvim_get_current_win()
  for _, w in ipairs(vim.fn.win_findbuf(bufnr)) do
    if vim.api.nvim_win_is_valid(w) then
      vim.api.nvim_set_current_win(w)
      return true
    end
  end
  local target = current
  local curbuf = vim.api.nvim_win_get_buf(current)
  if vim.bo[curbuf].filetype == 'netrw' then
    for _, w in ipairs(vim.api.nvim_tabpage_list_wins(vim.api.nvim_win_get_tabpage(current))) do
      if w ~= current and vim.api.nvim_win_is_valid(w) then
        local b = vim.api.nvim_win_get_buf(w)
        if vim.bo[b].filetype ~= 'netrw' then
          target = w
          break
        end
      end
    end
  end
  local ok = pcall(vim.api.nvim_win_set_buf, target, bufnr)
  if ok then
    vim.api.nvim_set_current_win(target)
  end
  return ok
end

return M
