-- Flatline colorscheme
-- Palette from ~/Dev/flatline.css

local palette = {
  bg = "#1a1d23",
  surface = "#2a2e38",
  text = "#c4c7cc",

  teal = "#5fa8a0",
  terracotta = "#b87a6b",

  slate = "#7a88a0",

  mustard = "#b8a15f",
  clay = "#b87f5f",
  mauve = "#8b7a99",

  steel = "#5f7fa8",
  sage = "#6b8577",
  plum = "#b87a99",
}

local hl = vim.api.nvim_set_hl

local function apply()
  -- Base
  hl(0, "Normal", { fg = palette.text, bg = palette.bg })
  hl(0, "NormalFloat", { fg = palette.text, bg = palette.surface })
  hl(0, "NormalNC", { fg = palette.text, bg = palette.bg })
  hl(0, "ColorColumn", { bg = palette.surface })
  hl(0, "Cursor", { fg = palette.bg, bg = palette.teal })
  hl(0, "lCursor", { fg = palette.bg, bg = palette.teal })
  hl(0, "CursorLine", { bg = palette.surface })
  hl(0, "CursorColumn", { bg = palette.surface })
  hl(0, "LineNr", { fg = palette.slate })
  hl(0, "CursorLineNr", { fg = palette.teal })
  hl(0, "SignColumn", { fg = palette.slate, bg = palette.bg })
  hl(0, "FoldColumn", { fg = palette.slate, bg = palette.bg })
  hl(0, "Folded", { fg = palette.slate, bg = palette.surface })
  hl(0, "VertSplit", { fg = palette.surface })
  hl(0, "WinSeparator", { fg = palette.surface })

  -- Visual
  hl(0, "Visual", { bg = palette.surface, bold = true })
  hl(0, "VisualNOS", { bg = palette.surface, underline = true })

  -- Search
  hl(0, "Search", { fg = palette.bg, bg = palette.mustard })
  hl(0, "IncSearch", { fg = palette.bg, bg = palette.mustard })
  hl(0, "CurSearch", { fg = palette.bg, bg = palette.teal })
  hl(0, "Substitute", { fg = palette.bg, bg = palette.terracotta })

  -- Messages
  hl(0, "MsgArea", { fg = palette.text, bg = palette.bg })
  hl(0, "ModeMsg", { fg = palette.teal, bold = true })
  hl(0, "MsgSeparator", { fg = palette.slate })
  hl(0, "MoreMsg", { fg = palette.teal })
  hl(0, "Question", { fg = palette.teal })
  hl(0, "WarningMsg", { fg = palette.mustard })
  hl(0, "ErrorMsg", { fg = palette.terracotta })
  hl(0, "DiagnosticError", { fg = palette.terracotta })
  hl(0, "DiagnosticWarn", { fg = palette.mustard })
  hl(0, "DiagnosticInfo", { fg = palette.steel })
  hl(0, "DiagnosticHint", { fg = palette.slate })
  hl(0, "DiagnosticOk", { fg = palette.sage })

  -- Popup
  hl(0, "Pmenu", { fg = palette.text, bg = palette.surface })
  hl(0, "PmenuSel", { fg = palette.bg, bg = palette.teal })
  hl(0, "PmenuSbar", { bg = palette.surface })
  hl(0, "PmenuThumb", { bg = palette.slate })

  -- Statusline
  hl(0, "StatusLine", { fg = palette.text, bg = palette.surface })
  hl(0, "StatusLineNC", { fg = palette.slate, bg = palette.bg })

  -- Tabline
  hl(0, "TabLine", { fg = palette.slate, bg = palette.bg })
  hl(0, "TabLineFill", { bg = palette.bg })
  hl(0, "TabLineSel", { fg = palette.text, bg = palette.surface })

  -- Spelling
  hl(0, "SpellBad", { undercurl = true, sp = palette.terracotta })
  hl(0, "SpellCap", { undercurl = true, sp = palette.steel })
  hl(0, "SpellLocal", { undercurl = true, sp = palette.teal })
  hl(0, "SpellRare", { undercurl = true, sp = palette.mauve })

  -- Diff
  hl(0, "DiffAdd", { fg = palette.sage, bg = palette.surface })
  hl(0, "DiffChange", { fg = palette.mustard, bg = palette.surface })
  hl(0, "DiffDelete", { fg = palette.terracotta, bg = palette.surface })
  hl(0, "DiffText", { fg = palette.teal, bg = palette.surface })
  hl(0, "diffAdded", { fg = palette.sage })
  hl(0, "diffRemoved", { fg = palette.terracotta })
  hl(0, "diffChanged", { fg = palette.mustard })
  hl(0, "diffFile", { fg = palette.teal })
  hl(0, "diffLine", { fg = palette.slate })

  -- Syntax: Standard
  hl(0, "Comment", { fg = palette.slate, italic = true })
  hl(0, "Constant", { fg = palette.clay })
  hl(0, "String", { fg = palette.sage })
  hl(0, "Character", { fg = palette.clay })
  hl(0, "Number", { fg = palette.clay })
  hl(0, "Boolean", { fg = palette.teal })
  hl(0, "Float", { fg = palette.clay })

  hl(0, "Identifier", { fg = palette.plum })
  hl(0, "Function", { fg = palette.teal })
  hl(0, "Statement", { fg = palette.mauve })
  hl(0, "Conditional", { fg = palette.mauve })
  hl(0, "Repeat", { fg = palette.mauve })
  hl(0, "Label", { fg = palette.steel })
  hl(0, "Operator", { fg = palette.text })
  hl(0, "Keyword", { fg = palette.mauve })
  hl(0, "Exception", { fg = palette.mauve })

  hl(0, "PreProc", { fg = palette.teal })
  hl(0, "Include", { fg = palette.teal })
  hl(0, "Define", { fg = palette.mauve })
  hl(0, "Macro", { fg = palette.plum })
  hl(0, "PreCondit", { fg = palette.mauve })

  hl(0, "Type", { fg = palette.steel })
  hl(0, "StorageClass", { fg = palette.steel })
  hl(0, "Structure", { fg = palette.steel })
  hl(0, "Typedef", { fg = palette.steel })

  hl(0, "Special", { fg = palette.mustard })
  hl(0, "SpecialChar", { fg = palette.mustard })
  hl(0, "Tag", { fg = palette.teal })
  hl(0, "Delimiter", { fg = palette.slate })
  hl(0, "SpecialComment", { fg = palette.slate, italic = true })
  hl(0, "Debug", { fg = palette.terracotta })

  hl(0, "Underlined", { underline = true })
  hl(0, "Ignore", { fg = palette.slate })
  hl(0, "Error", { fg = palette.terracotta })
  hl(0, "Todo", { fg = palette.mustard, bold = true })

  -- Treesitter
  hl(0, "@variable", { fg = palette.text })
  hl(0, "@variable.builtin", { fg = palette.terracotta })
  hl(0, "@variable.parameter", { fg = palette.plum })
  hl(0, "@variable.member", { fg = palette.text })
  hl(0, "@constant", { fg = palette.clay })
  hl(0, "@constant.builtin", { fg = palette.teal })
  hl(0, "@constant.macro", { fg = palette.clay })
  hl(0, "@module", { fg = palette.steel })
  hl(0, "@module.builtin", { fg = palette.steel })
  hl(0, "@string.regexp", { fg = palette.mustard })
  hl(0, "@string.escape", { fg = palette.mustard })
  hl(0, "@string.special", { fg = palette.mustard })
  hl(0, "@character.special", { fg = palette.mustard })
  hl(0, "@number", { fg = palette.clay })
  hl(0, "@number.float", { fg = palette.clay })
  hl(0, "@boolean", { fg = palette.teal })
  hl(0, "@type", { fg = palette.steel })
  hl(0, "@type.builtin", { fg = palette.steel })
  hl(0, "@type.definition", { fg = palette.steel })
  hl(0, "@attribute", { fg = palette.teal })
  hl(0, "@property", { fg = palette.text })
  hl(0, "@function", { fg = palette.teal })
  hl(0, "@function.builtin", { fg = palette.teal })
  hl(0, "@function.call", { fg = palette.teal })
  hl(0, "@function.macro", { fg = palette.plum })
  hl(0, "@function.method", { fg = palette.teal })
  hl(0, "@function.method.call", { fg = palette.teal })
  hl(0, "@constructor", { fg = palette.teal })
  hl(0, "@operator", { fg = palette.text })
  hl(0, "@keyword", { fg = palette.mauve })
  hl(0, "@keyword.coroutine", { fg = palette.mauve })
  hl(0, "@keyword.function", { fg = palette.mauve })
  hl(0, "@keyword.operator", { fg = palette.mauve })
  hl(0, "@keyword.import", { fg = palette.teal })
  hl(0, "@keyword.type", { fg = palette.steel })
  hl(0, "@keyword.modifier", { fg = palette.steel })
  hl(0, "@keyword.repeat", { fg = palette.mauve })
  hl(0, "@keyword.return", { fg = palette.mauve })
  hl(0, "@keyword.debug", { fg = palette.terracotta })
  hl(0, "@keyword.exception", { fg = palette.mauve })
  hl(0, "@keyword.conditional", { fg = palette.mauve })
  hl(0, "@keyword.directive", { fg = palette.mauve })
  hl(0, "@keyword.directive.define", { fg = palette.mauve })
  hl(0, "@punctuation.delimiter", { fg = palette.slate })
  hl(0, "@punctuation.bracket", { fg = palette.slate })
  hl(0, "@punctuation.special", { fg = palette.slate })
  hl(0, "@comment", { fg = palette.slate, italic = true })
  hl(0, "@comment.documentation", { fg = palette.slate, italic = true })
  hl(0, "@comment.error", { fg = palette.terracotta, italic = true })
  hl(0, "@comment.warning", { fg = palette.mustard, italic = true })
  hl(0, "@comment.todo", { fg = palette.teal, bold = true })
  hl(0, "@comment.note", { fg = palette.steel, italic = true })
  hl(0, "@markup.heading", { fg = palette.teal, bold = true })
  hl(0, "@markup.heading.1", { fg = palette.teal, bold = true })
  hl(0, "@markup.heading.2", { fg = palette.steel, bold = true })
  hl(0, "@markup.heading.3", { fg = palette.mauve, bold = true })
  hl(0, "@markup.heading.4", { fg = palette.clay, bold = true })
  hl(0, "@markup.strong", { bold = true })
  hl(0, "@markup.italic", { italic = true })
  hl(0, "@markup.strikethrough", { strikethrough = true })
  hl(0, "@markup.underline", { underline = true })
  hl(0, "@markup.link", { fg = palette.steel })
  hl(0, "@markup.link.label", { fg = palette.plum })
  hl(0, "@markup.link.url", { fg = palette.slate, underline = true })
  hl(0, "@markup.raw", { fg = palette.clay })
  hl(0, "@markup.list", { fg = palette.teal })
  hl(0, "@markup.list.checked", { fg = palette.sage })
  hl(0, "@markup.list.unchecked", { fg = palette.slate })

  -- LSP
  hl(0, "@lsp.type.class", { fg = palette.steel })
  hl(0, "@lsp.type.enum", { fg = palette.steel })
  hl(0, "@lsp.type.enumMember", { fg = palette.clay })
  hl(0, "@lsp.type.interface", { fg = palette.steel })
  hl(0, "@lsp.type.struct", { fg = palette.steel })
  hl(0, "@lsp.type.typeParameter", { fg = palette.steel })
  hl(0, "@lsp.type.macro", { fg = palette.plum })

  -- Diagnostics underlines
  hl(0, "DiagnosticUnderlineError", { undercurl = true, sp = palette.terracotta })
  hl(0, "DiagnosticUnderlineWarn", { undercurl = true, sp = palette.mustard })
  hl(0, "DiagnosticUnderlineInfo", { undercurl = true, sp = palette.steel })
  hl(0, "DiagnosticUnderlineHint", { undercurl = true, sp = palette.slate })

  -- Float shadow
  hl(0, "FloatShadow", { bg = palette.surface, blend = 80 })
  hl(0, "FloatShadowThrough", { bg = palette.bg, blend = 80 })

  -- Treesitter context
  hl(0, "TreesitterContext", { bg = palette.surface })
end

vim.cmd("hi clear")
if vim.fn.exists("syntax_on") == 1 then
  vim.cmd("syntax reset")
end

vim.g.colors_name = "flatline"
vim.opt.termguicolors = true

apply()

return palette
