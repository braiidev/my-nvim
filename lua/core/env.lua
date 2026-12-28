-- Garantiza que nvim encuentre las herramientas de usuario aunque el shell
-- (tmux, sesión vieja, SSH) no haya cargado ~/.local/bin ni ~/.npm-global/bin.

local M = {}

local function prepend(dir)
  if not dir or dir == '' then return false end
  local path = vim.env.PATH or ''
  for entry in path:gmatch('[^:]+') do
    if entry == dir then return false end
  end
  vim.env.PATH = path == '' and dir or (dir .. ':' .. path)
  return true
end

function M.setup()
  local home = vim.env.HOME
  if not home or home == '' then
    home = vim.fn.expand('~')
  end
  if not home or home == '' or home == '~' then return end
  -- Mismo orden que install.sh: ~/.local/bin antes que ~/.npm-global/bin.
  prepend(home .. '/.npm-global/bin')
  prepend(home .. '/.local/bin')
end

M.setup()

return M
