-- Autoactualización de my-nvim: fetch async con throttle de 24h,
-- aviso en statusline + :MyNvimUpdate (pull ff-only y :restart).

local M = { available = 0 }

local config = vim.fn.stdpath('config')
local state_file = vim.fn.stdpath('state') .. '/my-nvim-update'
local THROTTLE = 24 * 60 * 60
local checking = false
local updating = false

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO)
end

local function is_repo()
  return vim.fn.isdirectory(config .. '/.git') == 1
end

local function last_check()
  local f = io.open(state_file, 'r')
  if not f then return 0 end
  local txt = f:read('*a')
  f:close()
  return tonumber(txt) or 0
end

local function save_check()
  pcall(vim.fn.mkdir, vim.fn.stdpath('state'), 'p')
  local f = io.open(state_file, 'w')
  if f then
    f:write(tostring(os.time()))
    f:close()
  end
end

local function git(args, opts, on_exit)
  opts = opts or {}
  opts.text = true
  return vim.system({ 'git', '-C', config, unpack(args) }, opts, on_exit)
end

local function count_behind()
  local r = git({ 'rev-list', '--count', 'HEAD..origin/main' }):wait()
  if r.code ~= 0 then return 0 end
  return tonumber(vim.trim(r.stdout or '')) or 0
end

function M.set_available(n)
  M.available = n or 0
  pcall(vim.cmd.redrawstatus)
end

function M.indicator()
  return M.available > 0 and (' ↑' .. M.available) or ''
end

function M.check(opts)
  opts = opts or {}
  if checking or not is_repo() then return false end
  if not require('core.settings').get('update_check') then return false end
  if not opts.force and (os.time() - last_check()) < THROTTLE then return false end
  checking = true
  git({ 'fetch', '--quiet', 'origin', 'main' }, { timeout = 15000 }, function(res)
    vim.schedule(function()
      checking = false
      save_check()
      if res.code ~= 0 then return end
      local n = count_behind()
      M.set_available(n)
      if n > 0 and not opts.silent then
        notify(string.format(
          'Nueva actualización disponible (%d commits). Para actualizar: :MyNvim update', n))
      end
    end)
  end)
  return true
end

-- Síncrono solo para pruebas/verificación headless.
function M.check_sync(force)
  if not force and (os.time() - last_check()) < THROTTLE then return false end
  if not is_repo() then return false end
  local res = git({ 'fetch', '--quiet', 'origin', 'main' }, { timeout = 15000 }):wait()
  save_check()
  if res.code ~= 0 then return false end
  local n = count_behind()
  M.set_available(n)
  return true
end

function M.busy()
  return updating
end

function M.update(opts)
  opts = opts or {}
  if updating then
    notify('Actualización de my-nvim en curso.', vim.log.levels.WARN)
    return false
  end
  if not is_repo() then
    notify('No se puede actualizar: ' .. config .. ' no es un repo git.', vim.log.levels.ERROR)
    return false
  end
  local st = git({ 'status', '--porcelain' }):wait()
  if st.code ~= 0 then
    notify('No se puede actualizar: falló git status en ' .. config .. '.', vim.log.levels.ERROR)
    return false
  end
  if vim.trim(st.stdout or '') ~= '' then
    notify('No se puede actualizar: hay cambios locales en ' .. config .. '.', vim.log.levels.ERROR)
    return false
  end
  local before = vim.trim(git({ 'rev-parse', 'HEAD' }):wait().stdout or '')
  updating = true

  local function finish(msg)
    updating = false
    if opts.restart == false then return end
    notify(msg, vim.log.levels.INFO)
    vim.schedule(function()
      vim.cmd('restart')
    end)
  end

  local function sync_plugins()
    local child = {
      vim.v.progpath, '--headless',
      '-c', 'lua vim.pack.update(nil, { force = true, target = "lockfile" })',
      '-c', 'qa!',
    }
    vim.system(child, { text = true, timeout = 120000 }, function(sres)
      vim.schedule(function()
        if sres.code ~= 0 then
          updating = false
          local detail = vim.trim((sres.stderr or '') .. ' ' .. (sres.stdout or ''))
          notify('my-nvim actualizado, pero falló la sincronización de plugins: ' .. detail
            .. ' Ejecutá :packupdate ++lockfile y :restart.', vim.log.levels.ERROR)
          return
        end
        finish('my-nvim actualizado y plugins sincronizados; reiniciando Neovim...')
      end)
    end)
  end

  git({ 'pull', '--ff-only', 'origin', 'main' }, { timeout = 60000 }, function(res)
    vim.schedule(function()
      if res.code ~= 0 then
        updating = false
        local detail = vim.trim((res.stderr or '') .. ' ' .. (res.stdout or ''))
        notify('No se pudo actualizar my-nvim: ' .. detail, vim.log.levels.ERROR)
        return
      end
      local after = vim.trim(git({ 'rev-parse', 'HEAD' }):wait().stdout or '')
      if before == after then
        updating = false
        notify('my-nvim ya está en la última versión.', vim.log.levels.INFO)
        return
      end
      M.set_available(0)
      save_check()
      local diff = git({ 'diff', '--name-only', before, after, '--', 'nvim-pack-lock.json' }):wait()
      local lock_changed = diff.code == 0 and vim.trim(diff.stdout or '') ~= ''
      if lock_changed then
        sync_plugins()
      else
        finish('my-nvim actualizado; reiniciando Neovim...')
      end
    end)
  end)
  return true
end

vim.api.nvim_create_user_command('MyNvimUpdate', function()
  M.update()
end, { desc = 'Actualizar my-nvim (git pull --ff-only) y reiniciar Neovim' })

vim.api.nvim_create_autocmd('VimEnter', {
  once = true,
  callback = function()
    vim.schedule(function()
      if #vim.api.nvim_list_uis() == 0 then return end
      M.check()
    end)
  end,
})

return M
