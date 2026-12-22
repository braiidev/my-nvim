# PLAN — nvim IDE en sandbox (solo plano, sin código todavía)

Fecha base: 2026-12-22. Este archivo es el plano completo a aprobar.
`_keys/` queda intacto (solo lectura como fuente de ideas); todo se construye en `_sandbox_/`.

## Estado verificado `[verificado]`

- `_keys/` es backup, NO config viva: tiene spec con telescope/lsp/cmp/dap
  (`lua/plugins/spec.lua`) pero no está desplegado.
- La config viva no existe: `~/.config/nvim` no existe, `~/.local/share/nvim/`
  está vacío → nvim 0.13.0 arranca vanilla. Eso explica el «editor plano».
- LSPs hoy: NO están pyright, typescript-language-server, html/css servers,
  bash-language-server, ruff, black. SÍ: emmet, prettier, eslint.
- `lua-language-server` roto: wrapper a ruta inexistente, `--version` exit 127.
- Herramientas presentes: git, node 23, python 3.14, cc/make, fzf, rg, `opencode` CLI.
  No están: codex, claude, aider, copilot, fd.

## Mol (resultado usable)

Neovim que al abrir un proyecto Python, JS/TS/React, Lua o web se comporta
como IDE: tema aplicado, árbol + fuzzy finder, LSP enganchado con diagnóstico,
autocompletado, formato al guardar, git visible, ayuda de keymaps descubrible,
y (fase final) `opencode` en un split. Verificable headless en esta máquina.

Corrida del sandbox (aislado, no toca la config viva):

```bash
cd ~/Dev/_keys
export XDG_CONFIG_HOME=$PWD NVIM_APPNAME=_sandbox_
export XDG_DATA_HOME=$PWD/_sandbox_/.data XDG_STATE_HOME=$PWD/_sandbox_/.state
nvim   # config = _sandbox_/init.lua ; datos/estado propios dentro del sandbox
```

## Decisiones [supuesto = las marco para tu aprobación]

| Tema | Decisión del plano |
|---|---|
| Base | Limpio en `_sandbox_/`; de `_keys/` solo se reutiliza la lista de ideas (`PLUGINS.md`), no el manager propio |
| Gestor | `vim.pack` nativo (nvim ≥0.12; acá 0.13) |
| Máquinas | Solo esta. Sin compat 0.11, sin clonar a otras. Rutas locales permitidas dentro del sandbox |
| Tema | Primario: **flatline oscuro propio** (rescatado del backup, sin plugin). Fallback: tema built-in. Catppuccin vs TokyoNight: **uno solo** como tema alternativo — ver OC-1 |
| Completion | `blink.cmp` (más rápido y simple que el `nvim-cmp` del backup) — ver OC-2 si preferís el viejo |
| IA | Fase final, no primordial. Fase A: split de terminal con `opencode` (cero plugins). Chat lateral + acciones sobre selección: molécula propia, proveedor se define ahí (OC-3) |
| Dashboard | Sin alpha-nvim: la pantalla de inicio es flatline + `:KeymapHelp`. Ver Siguientes |

## Árbol de piezas y conexiones

```
_sandbox_/
├── init.lua                  → carga core → config → lsp
├── lua/core/                 options (número, clipboard, leader) + keymaps base
├── lua/config/               keymap_help (:KeymapHelp, sin plugin)
├── colors/flatline.lua       tema propio oscuro (copia adaptada del backup)
└── lua/plugins/
    ├── spec + init vía vim.pack
    │     telescope (+plenary) ──→ buscar archivos/símbolos/ayuda
    │     nvim-tree + devicons ──→ árbol lateral
    │     lualine ───────────────→ statusline (lee devicons)
    │     gitsigns ──────────────→ marcas git en el margen
    │     nvim-treesitter ───────→ resaltado/indentación/textobjects
    │     blink.cmp + LuaSnip + friendly-snippets (deps vía vim.pack)
    │     conform.nvim ──────────→ formato al guardar (prettier/ruff)
    └── ai.lua (fase IA) ───────→ split `:terminal opencode`
Servidores LSP (comandos del sistema, no plugins):
  pyright+ruff (pip) · ts_ls/html/css/json (npm) · lua_ls real (binario local)
  emmet (ya instalado) · bashls (npm)
```

Conexiones críticas: devicons debe cargarlo el init antes que tree/lualine;
el completion lee snippets al arrancar (nunca lazy); conform delega en
prettier/ruff del sistema; el LSP usa `vim.lsp.config/enable` nativo
(como el backup, pero limpio).

## Moléculas y átomos (1 átomo = 1 criterio = 1 comando PASS)

Notación: `S=` el entorno exportado de arriba. PASS = salida literal + exit 0.

### M0 — Esqueleto (sin plugins todavía)
- [ ] A0.1 `_sandbox_/init.lua` mínimo vacío arranca → `nvim --headless +qa; echo $?` → `0`
- [ ] A0.2 `lua/core` con opciones (number, clipboard, leader=Space) →
      `nvim --headless +'lua print(vim.o.number, vim.g.mapleader)' +qa` → `true  `

### M1 — Estética y ayuda (tu dolor «plano, sin ayuda»)
- [ ] A1.1 `colors/flatline.lua` aplicado → `+'lua print(vim.g.colors_name)'` → `flatline`
- [ ] A1.2 `:KeymapHelp` abre buffer con los maps del leader →
      `+'lua print(vim.fn.exists(":KeymapHelp"))' +qa` → `2`

### M2 — Navegación e interfaz
- [ ] A2.1 Plugins vía `vim.pack`: telescope+plenary → `+'lua print(vim.fn.exists(":Telescope"))' +qa` → `2`
- [ ] A2.2 nvim-tree + devicons cargados antes del setup → toggle sin error:
      `+'NvimTreeToggle' +qa` exit 0
- [ ] A2.3 lualine + gitsigns: gitsigns marca líneas en un repo de prueba →
      `+'lua print(vim.b.gitsigns_status_dict ~= nil)' +qa` → `true`

### M3 — Edición potente
- [ ] A3.1 Treesitter con parsers python/js/ts/tsx/lua/html/css/json/yaml/bash/md →
      `+'lua print(#vim.treesitter.language.get_filetypes("python"))' +qa` → `>0`
- [ ] A3.2 blink.cmp + LuaSnip + friendly-snippets cargan →
      `+'lua print(pcall(require,"blink.cmp"))' +qa` → `true`

### M4 — LSP, lint, formato (el corazón IDE; Python, JS/TS, Lua, web)
- [ ] A4.0a Instalar Python: `pip install --user pyright ruff` (aprobado al construir) →
      `which pyright ruff` exit 0
- [ ] A4.0b Instalar web/JS: `npm i -g typescript-language-server vscode-langservers-extracted bash-language-server` →
      `which typescript-language-server` exit 0
- [ ] A4.0c Lua real sin el wrapper roto: binario local en el sandbox, ruta explícita en config →
      `_sandbox_/bin/lua-language-server --version` exit 0
- [ ] A4.1 `vim.lsp.config/enable` + maps `ld/li/lr/la/lf` → pyright engancha a `/tmp/prueba.py`:
      clientes ≥1 (script headless con `vim.wait`)
- [ ] A4.2 ts_ls engancha a un `.ts` y emmet a `.html` → mismo chequeo ≥1 por buffer
- [ ] A4.3 lua_ls engancha al propio `_sandbox_/init.lua` (dogfood) → ≥1
- [ ] A4.4 html/css/json/yaml/bash enganchan a muestras en `/tmp` → ≥1 cada uno
- [ ] A4.5 Formato al guardar: conform+prettier (JS) y ruff (Python) →
      archivo de prueba desordenado → `:w` headless → `grep` del formato esperado

### M5 — Debug (fase 2, después de M4 verde)
- [ ] A5.1 nvim-dap + dap-ui + virtual-text (deps vía vim.pack, sin manager propio) →
      breakpoint en script Python de prueba con `debugpy` (pip) y sesión que arranca/pará
      (verificación asistida: log de DAP sin error de adapter)
- [ ] A5.2 Debug JS/TS con adapter de node → mismo criterio sobre script de prueba
  Runner de tests (neotest): va a Siguientes, no entra a este plano.

### M6 — IA (fase final, no primordial)
- [ ] A6.1 `<leader>ai` abre split `:terminal opencode` (sin plugin nuevo) →
      buffer tipo `terminal` abierto y proceso opencode vivo
- [ ] A6.2 Chat lateral + acciones sobre selección (explicar/refactorizar/tests):
      **no se construye sin OC-3** (elección de plugin/proveedor: opencode.nvim,
      CodeCompanion…, cloud vs local se configura en opencode, nunca keys en el repo)

## Presupuesto (rangos, sin precisión falsa)

| Molécula | Átomos | Rango |
|---|---|---|
| M0 Esqueleto | 2 | 15–30 min |
| M1 Estética/ayuda | 2 | 30–60 min |
| M2 Navegación/UI | 3 | 1–2 h |
| M3 Edición | 2 | 1–2 h (compilación de parsers incluida) |
| M4 LSP/lint/format | 8 | 2–4 h (instalaciones y descargas dominan) |
| M5 Debug | 2 | 1–2 h |
| M6 IA fase A | 1 | 15–30 min |
| **Total** | **20** | **≈ 6–11 h en sesiones** (sin contar esperas de red) |

Riesgos: red/descargas de plugins y servidores; compatibilidad de ruedas
pyright con Python 3.14; nombre exacto de binarios de `vscode-langservers-extracted`
al instalar (se fija en A4.0b, no antes); parsers treesitter necesitan cc (presente).

## NO incluye

- IA inline/ghost-text (descartada por vos), chat IA hasta aprobar OC-3.
- Manager propio `bdev`, copiar el backup tal cual, alpha-nvim.
- DAP completo multi-lenguaje, runner de tests, neotest.
- Compatibilidad 0.11 ni despliegue a las otras máquinas.
- Promover a `~/.config/nvim`: molécula final aparte, con tu OK explícito
  (hoy esa ruta está vacía: copiar el sandbox verificado es recién el cierre).

## Órdenes de cambio pendientes (se aprueban antes de construirlas)

- OC-1 — Tema alternativo: Catppuccin **o** TokyoNight (uno solo) — costo: 1 plugin más — aprobado: no
- OC-2 — Volver a nvim-cmp en vez de blink.cmp — costo: +4 plugins y config — aprobado: no
- OC-3 — Plugin de chat IA lateral + proveedor (cloud/local) — costo: se estima al abrir M6.2 — aprobado: no

## Siguientes

- Runner de tests (neotest) para Python/JS, outline de símbolos (aerial), render-markdown.
- Evaluación de DAP avanzada (virtual-text/dap-ui ya opcionales en M5).
- Promoción del sandbox a `~/.config/nvim` y, recién ahí, portabilidad si la pedís.

## Aprobación

Aprobás este plano + presupuesto → primer átomo de construcción: materializar
`TODO.md` del sandbox desde estos átomos y recién después A0.1.
Un átomo por turno, cierre solo con PASS (salida literal + exit 0).
