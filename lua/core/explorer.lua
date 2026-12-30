-- Explorador de archivos sobre netrw (A9.1).
-- Navegación, preview, selección, clonar/mover/borrar/renombrar/crear.
-- Mapas buffer-local solo en buffers filetype=netrw.

local M = {}

local uv = vim.uv or vim.loop
local ns = vim.api.nvim_create_namespace('my_nvim_explorer')
local HIDE_PATTERN = [[^\.\([^./]\|\.[^./]\)]]

M.show_hidden = false

-- Estado por ventana del explorador (netrw recrea el buffer al cambiar de dir).
local selected = {}     -- [win] = { [abs_path] = true }
local pending = {}      -- [win] = { items = { abs_path, ... } }
local last_dir = {}     -- [win] = último dir mostrado
local preview = {}      -- [win] = { win, buf, view, pbuf } (reemplaza la ventana principal)

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO, { title = 'Explorador' })
end

local function join(dir, name)
  if dir == '/' then
    return '/' .. name
  end
  return dir .. '/' .. name
end

local function basename(path)
  return vim.fn.fnamemodify(path, ':t')
end

local function norm_dir(dir)
  dir = vim.fn.simplify(dir or '')
  if dir == '' then
    return ''
  end
  dir = dir:gsub('/+$', '')
  if dir == '' then
    return '/'
  end
  return dir
end

local function curdir(buf)
  local d = vim.b[buf].netrw_curdir
  if not d or d == '' then
    d = vim.api.nvim_buf_get_name(buf)
    if vim.fn.isdirectory(d) == 1 then
      d = vim.fn.fnamemodify(d, ':p')
    else
      d = vim.fn.getcwd()
    end
  end
  return norm_dir(d)
end

local function apply_hidden()
  vim.g.netrw_list_hide = HIDE_PATTERN
  vim.g.netrw_hide = M.show_hidden and 0 or 1
end

local function lstat(path)
  return uv.fs_lstat(path)
end

local function is_dir_path(path)
  local st = lstat(path)
  if not st then
    return false
  end
  if st.type == 'directory' then
    return true
  end
  if st.type == 'link' then
    return vim.fn.isdirectory(path) == 1
  end
  return false
end

local function parse_line(win, lnum)
  local buf = vim.api.nvim_win_get_buf(win)
  local dir = curdir(buf)
  local banner = vim.w[win].netrw_bannercnt or 0
  local line = vim.api.nvim_buf_get_lines(buf, lnum - 1, lnum, false)[1]
  if not line or line == '' or lnum <= banner or line:sub(1, 1) == '"' then
    return nil
  end
  if line == '../' then
    return { special = 'parent', raw = line, is_dir = true, path = vim.fn.fnamemodify(dir, ':h') }
  end
  if line == './' then
    return { special = 'current', raw = line, is_dir = true, path = dir }
  end

  local raw = line:gsub('\t.*$', '')
  local name = raw
  if name:sub(-1) == '/' then
    name = name:sub(1, -2)
  end
  local path = join(dir, name)
  if not lstat(path) and name:match('[@*=|?]$') then
    name = name:sub(1, -2)
    path = join(dir, name)
  end
  local st = lstat(path)
  if not st then
    return nil
  end
  local is_dir = st.type == 'directory' or (st.type == 'link' and vim.fn.isdirectory(path) == 1)
  return { name = name, path = path, is_dir = is_dir, raw = raw }
end

local function current_item(win)
  if not vim.api.nvim_win_is_valid(win) then
    return nil
  end
  local lnum = vim.api.nvim_win_get_cursor(win)[1]
  return parse_line(win, lnum)
end

local function normal_item(win)
  local it = current_item(win)
  if it and not it.special then
    return it
  end
  return nil
end

local function find_line(win, name)
  local buf = vim.api.nvim_win_get_buf(win)
  local n = vim.api.nvim_buf_line_count(buf)
  for lnum = 1, n do
    local it = parse_line(win, lnum)
    if it then
      if it.special then
        if it.raw == name then
          return lnum
        end
      elseif it.name == name then
        return lnum
      end
    end
  end
  return nil
end

local function sorted_selected(win)
  local sel = selected[win]
  if not sel then
    return {}
  end
  local arr = {}
  for p in pairs(sel) do
    arr[#arr + 1] = p
  end
  table.sort(arr)
  return arr
end

local function render(win)
  if not vim.api.nvim_win_is_valid(win) then
    return
  end
  local buf = vim.api.nvim_win_get_buf(win)
  if vim.bo[buf].filetype ~= 'netrw' then
    return
  end
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local sel = selected[win] or {}
  local pend = {}
  if pending[win] then
    for _, p in ipairs(pending[win].items) do
      pend[p] = true
    end
  end
  local n = vim.api.nvim_buf_line_count(buf)
  for lnum = 1, n do
    local it = parse_line(win, lnum)
    if it and not it.special then
      local tags = ''
      local hl = nil
      if sel[it.path] then
        tags = tags .. ' [S]'
        hl = 'DiagnosticInfo'
      end
      if pend[it.path] then
        tags = tags .. ' [X]'
        hl = hl or 'WarningMsg'
      end
      if tags ~= '' then
        vim.api.nvim_buf_set_extmark(buf, ns, lnum - 1, 0, {
          virt_text = { { tags, hl } },
          virt_text_pos = 'eol',
        })
      end
    end
  end
end

local function preview_window(win)
  local st = preview[win]
  if st and vim.api.nvim_win_is_valid(st.win) and vim.wo[st.win].previewwindow then
    return st
  end
  preview[win] = nil
  return nil
end

local function load_preview_buf(path)
  local b = vim.fn.bufadd(path)
  vim.fn.bufload(b)
  return b
end

local function drop_buf(b, keep)
  if not b or b == keep or not vim.api.nvim_buf_is_valid(b) then
    return
  end
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_buf(w) == b then
      return
    end
  end
  pcall(vim.api.nvim_buf_delete, b, { force = true })
end

local function close_preview(win)
  local st = preview_window(win)
  if st then
    local pv = st.win
    if vim.api.nvim_win_is_valid(pv) then
      if st.buf and vim.api.nvim_buf_is_valid(st.buf) then
        pcall(vim.api.nvim_win_set_buf, pv, st.buf)
        if st.view then
          pcall(vim.api.nvim_win_call, pv, function()
            vim.fn.winrestview(st.view)
          end)
        end
        pcall(function()
          vim.wo[pv].previewwindow = false
        end)
      else
        pcall(vim.api.nvim_win_close, pv, true)
      end
    end
    drop_buf(st.pbuf, st.buf)
  end
  preview[win] = nil
end

local function find_main_win(win)
  local tab = vim.api.nvim_win_get_tabpage(win)
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
    if w ~= win and vim.api.nvim_win_is_valid(w) and not vim.wo[w].previewwindow then
      local b = vim.api.nvim_win_get_buf(w)
      if vim.bo[b].filetype ~= 'netrw' then
        return w
      end
    end
  end
  return nil
end

local function check_preview_file(it)
  if not it or it.is_dir then
    return nil, 'Preview: solo archivos'
  end
  local fs = uv.fs_stat(it.path)
  if not fs or fs.type ~= 'file' then
    return nil, 'Preview: no es un archivo regular'
  end
  if fs.size > 1024 * 1024 then
    return nil, 'Preview: archivo demasiado grande (>1 MB)'
  end
  local fd = uv.fs_open(it.path, 'r', 438)
  if not fd then
    return nil, 'Preview: no se pudo leer ' .. it.name
  end
  local chunk = uv.fs_read(fd, 8192, 0) or ''
  uv.fs_close(fd)
  if chunk:find('\0', 1, true) then
    return nil, 'Preview: archivo binario'
  end
  return true
end

local function preview_show(w, it)
  if not it then
    return false, 'Preview: solo archivos'
  end
  local st = preview_window(w)
  if st and st.path == it.path then
    return true
  end
  local ok, err = check_preview_file(it)
  if not ok then
    return false, err
  end
  local pbuf = load_preview_buf(it.path)
  if st then
    local old = st.pbuf
    pcall(vim.api.nvim_win_set_buf, st.win, pbuf)
    st.pbuf = pbuf
    st.path = it.path
    drop_buf(old, st.buf)
  else
    local main = find_main_win(w)
    if main then
      local main_buf = vim.api.nvim_win_get_buf(main)
      local view = vim.api.nvim_win_call(main, function()
        return vim.fn.winsaveview()
      end)
      local set_ok, set_err = pcall(vim.api.nvim_win_set_buf, main, pbuf)
      if not set_ok then
        drop_buf(pbuf, main_buf)
        return false, 'Preview falló: ' .. tostring(set_err)
      end
      vim.wo[main].previewwindow = true
      preview[w] = { win = main, buf = main_buf, view = view, pbuf = pbuf, path = it.path }
    else
      local old_width = vim.api.nvim_win_get_width(w)
      vim.cmd('rightbelow vsplit')
      local pv = vim.api.nvim_get_current_win()
      local set_ok, set_err = pcall(vim.api.nvim_win_set_buf, pv, pbuf)
      if not set_ok then
        pcall(vim.api.nvim_win_close, pv, true)
        drop_buf(pbuf, nil)
        return false, 'Preview falló: ' .. tostring(set_err)
      end
      vim.wo[pv].previewwindow = true
      local target = math.max(1, math.floor(vim.o.columns * 25 / 100))
      if old_width < target then
        target = old_width
      end
      pcall(vim.api.nvim_win_set_width, w, target)
      preview[w] = { win = pv, pbuf = pbuf, path = it.path }
    end
  end
  if vim.api.nvim_get_current_win() ~= w and vim.api.nvim_win_is_valid(w) then
    vim.api.nvim_set_current_win(w)
  end
  return true
end

local function refresh_preview_cursor(w)
  if not preview_window(w) then
    return
  end
  local it = normal_item(w)
  if not it or it.is_dir then
    return
  end
  preview_show(w, it)
end

local function install_maps(win)
  local buf = vim.api.nvim_win_get_buf(win)
  if vim.bo[buf].filetype ~= 'netrw' then
    return
  end
  vim.b[buf].my_nvim_explorer_maps = true
  if not last_dir[win] then
    last_dir[win] = curdir(buf)
  end

  local function map(lhs, fn)
    vim.keymap.set('n', lhs, fn, {
      buffer = buf,
      silent = true,
      nowait = true,
    })
  end

  local function navigate(dir, keep_name)
    local w = vim.api.nvim_get_current_win()
    local old = last_dir[w]
    dir = norm_dir(dir)
    if old and old ~= dir then
      selected[w] = nil
      close_preview(w)
    end
    local ok, err = pcall(vim.api.nvim_win_call, w, function()
      vim.cmd('silent Explore ' .. vim.fn.fnameescape(dir))
    end)
    if not ok then
      notify('No se pudo abrir ' .. dir .. ': ' .. tostring(err), vim.log.levels.ERROR)
      return
    end
    local nbuf = vim.api.nvim_win_get_buf(w)
    last_dir[w] = curdir(nbuf)
    install_maps(w)
    if keep_name then
      local lnum = find_line(w, keep_name)
      if lnum then
        vim.api.nvim_win_set_cursor(w, { lnum, 0 })
      end
    end
    render(w)
  end

  local function refresh(keep_name)
    local w = vim.api.nvim_get_current_win()
    local buf = vim.api.nvim_win_get_buf(w)
    local lnum0 = vim.api.nvim_win_get_cursor(w)[1]
    if not keep_name then
      local it = current_item(w)
      keep_name = it and (it.special and it.raw or it.name) or nil
    end
    navigate(curdir(buf), keep_name)
    if keep_name and not find_line(w, keep_name) and vim.api.nvim_win_is_valid(w) then
      local n = vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(w))
      vim.api.nvim_win_set_cursor(w, { math.max(1, math.min(lnum0, n)), 0 })
    end
    render(w)
  end

  local function open_item()
    local w = vim.api.nvim_get_current_win()
    local it = current_item(w)
    if not it then
      return
    end
    if preview_window(w) then
      close_preview(w)
    end
    if it.special == 'parent' then
      navigate(it.path)
      return
    end
    if it.special == 'current' then
      refresh()
      return
    end
    if it.is_dir then
      navigate(it.path)
      return
    end
    local main = find_main_win(w)
    if main then
      local ok, err = pcall(vim.api.nvim_win_call, main, function()
        vim.cmd('silent edit ' .. vim.fn.fnameescape(it.path))
      end)
      if not ok then
        notify('No se pudo abrir ' .. it.name .. ': ' .. tostring(err), vim.log.levels.ERROR)
        return
      end
      vim.api.nvim_set_current_win(main)
    else
      local ok, err = pcall(vim.cmd, 'silent edit ' .. vim.fn.fnameescape(it.path))
      if not ok then
        notify('No se pudo abrir ' .. it.name .. ': ' .. tostring(err), vim.log.levels.ERROR)
      end
    end
  end

  local function toggle_preview()
    local w = vim.api.nvim_get_current_win()
    if preview_window(w) then
      close_preview(w)
      if vim.api.nvim_win_is_valid(w) then
        vim.api.nvim_set_current_win(w)
      end
      return
    end
    local it = normal_item(w)
    local ok, err = preview_show(w, it)
    if not ok then
      notify(err, vim.log.levels.WARN)
    end
  end

  local function open_split(vertical)
    local w = vim.api.nvim_get_current_win()
    local it = normal_item(w)
    if not it or it.is_dir then
      notify('Split: solo archivos', vim.log.levels.WARN)
      return
    end
    if preview_window(w) then
      close_preview(w)
    end
    local main = find_main_win(w) or w
    local cmd = (vertical and 'vertical ' or '') .. 'split ' .. vim.fn.fnameescape(it.path)
    local ok, err = pcall(vim.api.nvim_win_call, main, function()
      vim.cmd('silent ' .. cmd)
    end)
    if not ok then
      notify('No se pudo abrir en split: ' .. tostring(err), vim.log.levels.ERROR)
    end
    vim.api.nvim_set_current_win(w)
  end

  local function close_or_quit()
    local w = vim.api.nvim_get_current_win()
    if preview_window(w) then
      close_preview(w)
      return
    end
    local tab = vim.api.nvim_win_get_tabpage(w)
    local wins = vim.api.nvim_tabpage_list_wins(tab)
    if #wins > 1 then
      pcall(vim.api.nvim_win_close, w, true)
    else
      vim.cmd('quit')
    end
  end

  local function toggle_hidden()
    M.show_hidden = not M.show_hidden
    apply_hidden()
    refresh()
    notify(M.show_hidden and 'Archivos ocultos: mostrando' or 'Archivos ocultos: ocultando')
  end

  local function yank_path()
    local w = vim.api.nvim_get_current_win()
    local paths = sorted_selected(w)
    if #paths == 0 then
      local it = normal_item(w)
      if it then
        paths = { it.path }
      end
    end
    if #paths == 0 then
      notify('Nada para copiar', vim.log.levels.WARN)
      return
    end
    local text = table.concat(paths, '\n')
    local ok = pcall(vim.fn.setreg, '+', text)
    local reg = '+'
    if not ok then
      vim.fn.setreg('"', text)
      reg = '"'
    end
    notify('Ruta copiada (' .. reg .. '): ' .. (paths[1] .. (#paths > 1 and (' (+' .. (#paths - 1) .. ')') or '')))
  end

  local function toggle_select()
    local w = vim.api.nvim_get_current_win()
    local it = normal_item(w)
    if not it then
      return
    end
    selected[w] = selected[w] or {}
    if selected[w][it.path] then
      selected[w][it.path] = nil
    else
      selected[w][it.path] = true
    end
    render(w)
  end

  local function prompt(text, default)
    local ok, res = pcall(vim.fn.input, text, default or '')
    if not ok or res == nil then
      return nil
    end
    return res
  end

  local function confirm(text)
    local ans = prompt(text .. ' (y/N): ', '')
    return ans ~= nil and ans:lower() == 'y'
  end

  local function is_inside(path, root)
    path = norm_dir(path)
    root = norm_dir(root)
    if root == '/' then
      return path:sub(1, 1) == '/' and path ~= '/'
    end
    return path:sub(1, #root + 1) == root .. '/'
  end

  local function has_git_component(path)
    for part in tostring(path):gmatch('[^/]+') do
      if part == '.git' then
        return true
      end
    end
    return false
  end

  local function remove_path(path)
    local st = lstat(path)
    if not st then
      return true
    end
    if st.type == 'directory' then
      local ok = vim.fn.delete(path, 'rf')
      if ok ~= 0 then
        return nil, 'no se pudo borrar ' .. path
      end
      return true
    end
    local ok, err = uv.fs_unlink(path)
    if not ok then
      return nil, tostring(err)
    end
    return true
  end

  local function copy_path(src, dst)
    local st = lstat(src)
    if not st then
      return nil, 'no existe ' .. src
    end
    if st.type == 'link' then
      local target = uv.fs_readlink(src)
      if not target then
        return nil, 'no se pudo leer symlink ' .. src
      end
      local ok, err = uv.fs_symlink(target, dst)
      if not ok then
        return nil, tostring(err)
      end
      return true
    end
    if st.type == 'directory' then
      local ok, err = uv.fs_mkdir(dst, st.mode % 512)
      if not ok then
        return nil, tostring(err)
      end
      for name in vim.fs.dir(src) do
        local a, b = copy_path(join(src, name), join(dst, name))
        if not a then
          return nil, b
        end
      end
      return true
    end
    if st.type == 'file' then
      local ok, err = uv.fs_copyfile(src, dst)
      if not ok then
        return nil, tostring(err)
      end
      return true
    end
    return nil, 'tipo no soportado en ' .. src
  end

  local function clone_name(src, n)
    local name = basename(src)
    local suffix = n == 1 and '-copia' or ('-copia' .. tostring(n))
    local st = lstat(src)
    if st and st.type == 'directory' then
      return name .. suffix
    end
    local base, ext = name:match('^(.*)(%.[^%.]+)$')
    if base and base ~= '' then
      return base .. suffix .. ext
    end
    return name .. suffix
  end

  -- Copia/mueve items a dest con diálogo de conflictos.
  -- mode: nil (sin conflictos), 'missing', 'overwrite'; devuelve 'cancel', 'noop' o 'done'
  local function transfer(win, items, dest, is_move)
    dest = norm_dir(dest)
    local dst_st = uv.fs_stat(dest)
    if not dst_st or dst_st.type ~= 'directory' then
      notify('Destino no es un directorio: ' .. dest, vim.log.levels.ERROR)
      return 'cancel'
    end
    local entries = {}
    local conflicts = {}
    for _, src in ipairs(items) do
      local name = basename(src)
      local dst = join(dest, name)
      if dst == src or (is_dir_path(src) and is_inside(dest, src)) then
        notify('Movimiento inválido: origen y destino incompatibles (' .. name .. ')', vim.log.levels.ERROR)
        return 'cancel'
      end
      local exists = lstat(dst) ~= nil
      entries[#entries + 1] = { src = src, dst = dst, name = name, conflict = exists }
      if exists then
        conflicts[#conflicts + 1] = name
      end
    end

    local action = 'all'
    if #conflicts > 0 then
      notify(
        string.format(
          'Existen %d de %d en destino: %s\n[S]olo faltantes  [O]verescribir  [C]ancelar',
          #conflicts,
          #entries,
          table.concat(conflicts, ', ')
        ),
        vim.log.levels.WARN
      )
      local choice
      while true do
        local ans = prompt('[S]olo faltantes / [O]verescribir / [C]ancelar: ', '')
        if ans == nil or ans == '' then
          choice = 'c'
        else
          choice = ans:sub(1, 1):lower()
        end
        if choice == 's' or choice == 'o' or choice == 'c' then
          break
        end
        notify('Opción inválida; usá S, O o C', vim.log.levels.WARN)
      end
      if choice == 'c' then
        return 'cancel'
      end
      if choice == 's' then
        action = 'missing'
      else
        if not confirm(string.format('¿Sobrescribir %d existente(s)?', #conflicts)) then
          return 'cancel'
        end
        action = 'overwrite'
      end
    end

    local todo = {}
    for _, e in ipairs(entries) do
      if action == 'overwrite' or not e.conflict then
        todo[#todo + 1] = e
      end
    end
    if #todo == 0 then
      notify('Nada para ' .. (is_move and 'mover' or 'copiar') .. ' (todos existen)', vim.log.levels.WARN)
      return 'noop'
    end

    for _, e in ipairs(todo) do
      if has_git_component(e.dst) then
        notify('No se puede sobreescribir .git: ' .. e.name, vim.log.levels.ERROR)
        return 'cancel'
      end
    end

    local done = 0
    for _, e in ipairs(todo) do
      if action == 'overwrite' and lstat(e.dst) then
        local rok, rerr = remove_path(e.dst)
        if not rok then
          notify('Error: ' .. tostring(rerr), vim.log.levels.ERROR)
          break
        end
      end
      local ok, err
      if is_move then
        local rn_ok, rn_err = uv.fs_rename(e.src, e.dst)
        if rn_ok then
          ok = true
        else
          -- fallback cross-device
          ok, err = copy_path(e.src, e.dst)
          if ok then
            local rok, rerr = remove_path(e.src)
            if not rok then
              ok, err = nil, rerr
            end
          else
            err = err or tostring(rn_err)
          end
        end
      else
        ok, err = copy_path(e.src, e.dst)
      end
      if not ok then
        notify('Error con ' .. e.name .. ': ' .. tostring(err), vim.log.levels.ERROR)
        break
      end
      done = done + 1
    end
    return 'done', done
  end

  local function paste(is_move)
    local w = vim.api.nvim_get_current_win()
    local pend = pending[w]
    if not pend or #pend.items == 0 then
      notify(
        is_move and 'No hay items cortados (X primero)' or 'No hay items cortados (X primero)',
        vim.log.levels.WARN
      )
      return
    end
    local it = normal_item(w)
    local dest = (it and it.is_dir) and it.path or curdir(vim.api.nvim_win_get_buf(w))
    local status, count = transfer(w, pend.items, dest, is_move)
    if status == 'done' then
      pending[w] = nil
      refresh()
      notify(string.format('%s %d item(s) en %s', is_move and 'Movido' or 'Copiado', count or 0, dest))
    end
  end

  local function clone()
    local w = vim.api.nvim_get_current_win()
    local items = sorted_selected(w)
    if #items == 0 then
      local it = normal_item(w)
      if it then
        items = { it.path }
      end
    end
    if #items == 0 then
      notify('Nada para clonar', vim.log.levels.WARN)
      return
    end
    local dir = curdir(vim.api.nvim_win_get_buf(w))
    local created = 0
    for _, src in ipairs(items) do
      if lstat(src) then
        local n = 1
        local dst
        while true do
          dst = join(dir, clone_name(src, n))
          if not lstat(dst) then
            break
          end
          n = n + 1
        end
        local ok, err = copy_path(src, dst)
        if not ok then
          notify('Error clonando ' .. basename(src) .. ': ' .. tostring(err), vim.log.levels.ERROR)
          break
        end
        created = created + 1
      end
    end
    if created > 0 then
      selected[w] = nil
      refresh()
      notify(string.format('Clonado(s) %d item(s)', created))
    end
  end

  local function do_cut()
    local w = vim.api.nvim_get_current_win()
    local items = sorted_selected(w)
    if #items == 0 then
      local it = normal_item(w)
      if it then
        items = { it.path }
      end
    end
    if #items == 0 then
      notify('Nada para cortar', vim.log.levels.WARN)
      return
    end
    pending[w] = { items = items }
    selected[w] = nil
    render(w)
    notify(string.format('CORTADO %d item(s) — V mueve, C copia, Esc cancela', #items))
  end

  local function cancel_pending()
    local w = vim.api.nvim_get_current_win()
    if pending[w] then
      pending[w] = nil
      render(w)
      notify('Corte cancelado')
    end
  end

  local function do_delete()
    local w = vim.api.nvim_get_current_win()
    local targets = sorted_selected(w)
    if #targets == 0 then
      local it = normal_item(w)
      if it then
        targets = { it.path }
      end
    end
    if #targets == 0 then
      notify('Nada para borrar', vim.log.levels.WARN)
      return
    end
    local root = norm_dir(vim.fn.getcwd())
    -- Validar todo el lote antes de pedir confirmación.
    for _, path in ipairs(targets) do
      path = norm_dir(path)
      if path == root or path == '/' then
        notify('No se puede borrar la raíz/cwd', vim.log.levels.ERROR)
        return
      end
      if has_git_component(path) then
        notify('No se puede borrar .git', vim.log.levels.ERROR)
        return
      end
      local st = lstat(path)
      if not st then
        notify('No existe: ' .. path, vim.log.levels.ERROR)
        return
      end
      if st.type == 'directory' and not is_inside(path, root) then
        notify('Borrado recursivo rechazado fuera del cwd: ' .. path, vim.log.levels.ERROR)
        return
      end
    end
    local names = {}
    for _, p in ipairs(targets) do
      names[#names + 1] = basename(p)
    end
    if not confirm('¿Borrar ' .. #targets .. ' item(s): ' .. table.concat(names, ', ') .. '?') then
      notify('Borrado cancelado')
      return
    end
    local deleted = 0
    for _, path in ipairs(targets) do
      local ok, err = remove_path(path)
      if not ok then
        notify('Error: ' .. tostring(err), vim.log.levels.ERROR)
        break
      end
      deleted = deleted + 1
    end
    if deleted > 0 then
      selected[w] = nil
      refresh()
      notify(string.format('Borrado(s) %d item(s)', deleted))
    end
  end

  local function do_rename()
    local w = vim.api.nvim_get_current_win()
    local it = normal_item(w)
    if not it then
      notify('Nada para renombrar', vim.log.levels.WARN)
      return
    end
    local dir = curdir(vim.api.nvim_win_get_buf(w))
    local attempt = it.name
    while true do
      local new_name = prompt('Renombrar ' .. it.name .. ' a: ', attempt)
      if not new_name or new_name == '' then
        return
      end
      if new_name == it.name then
        return
      end
      if new_name:find('/', 1, true) or new_name == '.' or new_name == '..' then
        notify('Nombre inválido (sin / ni . ..)', vim.log.levels.WARN)
        attempt = new_name
      else
        local dst = join(dir, new_name)
        if lstat(dst) then
          notify('Ya existe: ' .. new_name, vim.log.levels.WARN)
          attempt = new_name
        else
          local ok, err = uv.fs_rename(it.path, dst)
          if not ok then
            notify('No se pudo renombrar: ' .. tostring(err), vim.log.levels.ERROR)
            return
          end
          selected[w] = nil
          navigate(dir, new_name)
          notify('Renombrado: ' .. it.name .. ' -> ' .. new_name)
          return
        end
      end
    end
  end

  local function create_entry(is_dir)
    local w = vim.api.nvim_get_current_win()
    local dir = curdir(vim.api.nvim_win_get_buf(w))
    local attempt = ''
    local label = is_dir and 'Nueva carpeta: ' or 'Nuevo archivo: '
    while true do
      local name = prompt(label, attempt)
      if not name or name == '' then
        return
      end
      if name:find('/', 1, true) or name == '.' or name == '..' then
        notify('Nombre inválido (sin / ni . ..)', vim.log.levels.WARN)
        attempt = name
      else
        local path = join(dir, name)
        if lstat(path) then
          notify('Ya existe: ' .. name, vim.log.levels.WARN)
          attempt = name
        else
          local ok, err
          if is_dir then
            ok, err = uv.fs_mkdir(path, 493)
          else
            local fd
            fd, err = uv.fs_open(path, 'w', 420)
            if fd then
              uv.fs_close(fd)
              ok = true
            end
          end
          if not ok then
            notify('No se pudo crear: ' .. tostring(err), vim.log.levels.ERROR)
            attempt = name
          else
            selected[w] = nil
            navigate(dir, name)
            notify((is_dir and 'Carpeta creada: ' or 'Archivo creado: ') .. name)
            return
          end
        end
      end
    end
  end

  local function go_up()
    local w = vim.api.nvim_get_current_win()
    local buf = vim.api.nvim_win_get_buf(w)
    local dir = curdir(buf)
    local parent = vim.fn.fnamemodify(dir, ':h')
    if parent == dir then
      return
    end
    navigate(parent)
  end

  local function go_into()
    local w = vim.api.nvim_get_current_win()
    local it = normal_item(w)
    if it and it.is_dir then
      navigate(it.path)
    end
  end

  local function refresh_current()
    apply_hidden()
    refresh()
  end

  local function move_vertical(key)
    local w = vim.api.nvim_get_current_win()
    local count = vim.v.count1
    vim.cmd('normal! ' .. count .. key)
    if vim.api.nvim_win_is_valid(w) and preview_window(w) then
      refresh_preview_cursor(w)
    end
  end

  map('j', function() move_vertical('j') end)
  map('k', function() move_vertical('k') end)
  map('h', function() go_up() end)
  map('-', function() go_up() end)
  map('l', function() go_into() end)
  map('<CR>', function() open_item() end)
  map('E', function() open_item() end)
  map('p', function() toggle_preview() end)
  map('s', function() open_split(false) end)
  map('v', function() open_split(true) end)
  map('q', function() close_or_quit() end)
  map('H', function() toggle_hidden() end)
  map('Y', function() yank_path() end)
  map('S', function() toggle_select() end)
  map('C', function()
    if pending[vim.api.nvim_get_current_win()] then
      paste(false)
    else
      clone()
    end
  end)
  map('V', function() paste(true) end)
  map('X', function() do_cut() end)
  map('D', function() do_delete() end)
  map('R', function() do_rename() end)
  map('M', function() create_entry(true) end)
  map('T', function() create_entry(false) end)
  map('<Esc>', function() cancel_pending() end)
  map('<C-l>', function() refresh_current() end)
end

-- Inicialización: ocultar dotfiles por defecto y enganchar mapas en netrw.
apply_hidden()

vim.api.nvim_create_autocmd('FileType', {
  pattern = 'netrw',
  callback = function(args)
    local buf = args.buf
    vim.schedule(function()
      if not vim.api.nvim_buf_is_valid(buf) then
        return
      end
      local win = vim.fn.bufwinid(buf)
      if win == -1 then
        return
      end
      install_maps(win)
      render(win)
    end)
  end,
})

vim.api.nvim_create_autocmd('CursorMoved', {
  callback = function()
    if vim.bo.filetype ~= 'netrw' then
      return
    end
    local w = vim.api.nvim_get_current_win()
    if not preview[w] then
      return
    end
    vim.schedule(function()
      if not vim.api.nvim_win_is_valid(w) then
        return
      end
      if vim.api.nvim_get_current_win() ~= w then
        return
      end
      if vim.bo[vim.api.nvim_win_get_buf(w)].filetype ~= 'netrw' then
        return
      end
      refresh_preview_cursor(w)
    end)
  end,
})

vim.api.nvim_create_autocmd('WinClosed', {
  callback = function(args)
    local w = tonumber(args.match)
    if not w then
      return
    end
    if preview[w] then
      preview[w] = nil
    end
    selected[w] = nil
    pending[w] = nil
    last_dir[w] = nil
  end,
})

return M
