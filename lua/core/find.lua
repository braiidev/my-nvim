-- Adaptador de búsqueda (A2.1): fzf-lua detrás de una interfaz propia.
-- Alternativa nativa (documentada, NO implementada):
--   :find **/<patrón>, :grep <texto> (grepprg=rg), :buffers, :help, :oldfiles
--   y wildmenu (wildoptions=pum). Sin fuzzy ni preview.
local function call(fn, opts)
  local ok, fzf = pcall(require, 'fzf-lua')
  if not ok then
    vim.notify('fzf-lua no disponible', vim.log.levels.ERROR)
    return
  end
  fzf[fn](opts)
end

local M = {}

function M.files(opts) call('files', opts) end
function M.grep(opts) call('live_grep', opts) end
function M.buffers(opts) call('buffers', opts) end
function M.help(opts) call('helptags', opts) end
function M.recent(opts) call('oldfiles', opts) end
function M.symbols(opts) call('lsp_document_symbols', opts) end

return M
