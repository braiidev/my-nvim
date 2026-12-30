# TODO — nvim IDE en sandbox (inventario de necesidades)

Estado: plano aprobado (`PLAN.md`). Este TODO NO autoriza instalaciones ni
construcción todavía: primero se listan las necesidades reales en general y
se descompone pieza por pieza. `_keys/` intacto; trabajo solo en `_sandbox_/`.

## Qué es

Config IDE nueva y limpia en `_sandbox_/` con `vim.pack` (nvim 0.13, solo esta
máquina), probada aislada vía `XDG_CONFIG_HOME`/`NVIM_APPNAME=_sandbox_`/
`XDG_DATA_HOME`/`XDG_STATE_HOME` propios del sandbox (comando en `PLAN.md`).

Hoy `[verificado]`: `~/.config/nvim` no existe y `~/.local/share/nvim/` está
vacío → nvim arranca vanilla, sin tema, ayuda, LSP ni completion. Ese es el
problema a resolver, pieza por pieza.

## Dependencias externas (qué y cómo instalar — base para el futuro install.sh)

`vim.pack` instala los **plugins** fijados en `nvim-pack-lock.json` al primer
arranque; **no** instala binarios del sistema. `install.sh` (molécula final,
todavía no existe) debe chequear cada comando y correr lo que falte. Antes de
lanzar nvim, `PATH` debe incluir `~/.local/bin` y el prefijo global de npm
(`~/.npm-global/bin` en esta máquina; configurar con
`npm config set prefix ~/.npm-global`).

Chequeo rápido de lo que usa la config (lo que falte se instala con los
comandos de abajo):

```bash
for b in nvim git curl tar cc make fzf rg tree-sitter uv \
  pyright pyright-langserver ruff typescript-language-server \
  vscode-html-language-server vscode-css-language-server \
  vscode-json-language-server emmet-language-server \
  bash-language-server yaml-language-server taplo; do
  command -v "$b" >/dev/null || echo "FALTA: $b"
done
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/${NVIM_APPNAME:-nvim}"
"$CONFIG/bin/lua-language-server/bin/lua-language-server" --version >/dev/null \
  || echo "FALTA: lua-language-server en $CONFIG/bin/lua-language-server/"
```

### 1. Base del sistema (nvim ≥ 0.12, git, fzf, rg, toolchain)

- `nvim` 0.13.0 [verificado] — editor; instalar el binario oficial ≥ 0.12.
- `git` 2.53.0, `fzf` 0.57.0, `rg` 15.1.0, `curl`, `tar`, `cc`/`make` y
  `node` 23.11 / `npm` 11.21 [verificados] — en Debian/Ubuntu:
  `sudo apt install git curl tar build-essential ripgrep fzf nodejs npm`
  (o binarios oficiales de cada uno; npm con prefix en `$HOME`).
- `fzf` motor de `fzf-lua` (`,ff/fg/fb/fh/fr/fl`); `rg` búsqueda en `,fg`;
  `git` branch/estado en la statusline; `cc`/`make`/`curl`/`tar` compilan
  parsers de `nvim-treesitter`.
- `tree-sitter` CLI 0.27.3 — compila los parsers de P3.1:

  ```bash
  curl -fL https://github.com/tree-sitter/tree-sitter/releases/download/v0.27.3/tree-sitter-linux-x64.gz \
    | gunzip > ~/.local/bin/tree-sitter && chmod +x ~/.local/bin/tree-sitter
  tree-sitter --version   # tree-sitter 0.27.3
  ```

### 2. Python: `pyright` 1.1.414 + `ruff` 0.17.8 (LSP, lint y formato)

`pip3 install --user` está bloqueado por PEP 668 en Python 3.14; se instalan
como herramientas aisladas con `uv` (0.11.16, en `~/.local/bin`):

```bash
# si no está uv: curl -LsSf https://astral.sh/uv/install.sh | sh
uv tool install pyright==1.1.414   # deja pyright y pyright-langserver
uv tool install ruff==0.17.8       # deja ruff (también sirve `ruff server`)
```

Verificación: `pyright --version` → `pyright 1.1.414`;
`command -v pyright-langserver`; `ruff --version` → `ruff 0.17.8`.
Alternativa sin uv: `pipx install pyright==1.1.414` y
`pipx install ruff==0.17.8`.

### 3. JS/TS, web, shell, YAML y emmet (npm global)

Paquetes instalados en esta máquina (`~/.npm-global/bin`) y necesarios en una
nueva:

```bash
npm install -g \
  typescript@6.0.2 \
  typescript-language-server@6.1.0 \
  vscode-langservers-extracted@4.10.0 \
  bash-language-server@5.8.1 \
  yaml-language-server@2.0.0 \
  @olrtg/emmet-language-server@2.8.0
```

- `typescript-language-server` — LSP JS/JSX/TS/TSX (`ts_ls`), usa
  `typescript` 6.0.2 (ya estaba en esta máquina; `tsc --version`).
- `vscode-langservers-extracted` — binarios `vscode-html-language-server`,
  `vscode-css-language-server`, `vscode-json-language-server` (y eslint/markdown
  instalados pero no habilitados en P4).
- `bash-language-server` — LSP bash (`bash-language-server start`). Engancha
  sin `shellcheck`, pero no publica diagnósticos hasta tener `shellcheck`
  instalado (no forma parte de las instalaciones aprobadas de P4; ver
  Siguientes).
- `yaml-language-server` — LSP YAML (2.0.0).
- `@olrtg/emmet-language-server` 2.8.0 — emmet HTML/CSS/JSX/TSX; ya estaba en
  esta máquina (se instala aparte de A4.0b).

Verificación: `command -v` de cada binario de la lista del chequeo rápido.
Riesgo de portabilidad: nombres/versiones npm pueden cambiar; fijar al
construir el `install.sh`.

### 4. TOML: `taplo` 0.10.0 oficial (prebuilt, LSP incluido)

`@taplo/cli` 0.7.0 de npm se descartó en A4.5: su `taplo --version` reporta
0.9.0 pero el binario **no trae LSP** (`taplo lsp stdio` falla con `the LSP is
not part of this build`). Se usa el release oficial 0.10.0 en `~/.local/bin`:

```bash
curl -fL -o /tmp/taplo.gz \
  https://github.com/tamasfe/taplo/releases/download/0.10.0/taplo-linux-x86_64.gz
gunzip -c /tmp/taplo.gz > ~/.local/bin/taplo && chmod +x ~/.local/bin/taplo
# binario desempaquetado: sha256 dad2faf6377d2daa4f4fabf459fe7ccfb98a5448f0d4bca8270ca9acb0409bfe
taplo --version   # taplo 0.10.0; soporta `taplo lsp stdio`
```

En una máquina nueva, verificar que `~/.local/bin` esté antes que
`~/.npm-global/bin` en `PATH` (o no instalar `@taplo/cli`, que queda tapado).

### 5. Lua: `lua-language-server` 3.19.4 real (prebuilt oficial)

No se usa `/usr/bin/lua-language-server` (wrapper roto en esta máquina) ni se
toca; se instala dentro del repo, gitignorado en `.gitignore`:

```bash
# CONFIG = directorio de esta config (en el sandbox: la raíz de _sandbox_;
# al promover: ~/.config/nvim)
VER=3.19.4
mkdir -p "$CONFIG/bin/lua-language-server"
curl -fL -o /tmp/lua-language-server-$VER.tar.gz \
  "https://github.com/LuaLS/lua-language-server/releases/download/$VER/lua-language-server-$VER-linux-x64.tar.gz"
echo "a43117ea088ff99c5b312e57c2d491d5fe4d31c9014550778d95aee1e356a558  /tmp/lua-language-server-$VER.tar.gz" | sha256sum -c -
tar xzf /tmp/lua-language-server-$VER.tar.gz -C "$CONFIG/bin/lua-language-server"
"$CONFIG/bin/lua-language-server/bin/lua-language-server" --version   # 3.19.4
```

El layout del tar es `bin/lua-language-server`, `main.lua`, `script/`, `meta/`
y la config resuelve el binario con `vim.fn.stdpath('config')` (sin ruta de
máquina). En el sandbox `CONFIG` es la raíz de `_sandbox_/`.

### 6. Qué NO instala `install.sh` (por diseño)

- Plugins de nvim: los baja `vim.pack` desde `nvim-pack-lock.json`.
- Paquetes del proyecto (p. ej. `flask`): se instalan en el entorno de cada
  proyecto, no son dependencia global del editor.
- `shellcheck` (diagnóstico de bash), `shfmt` (formato bash; Lua ya se
  formatea con el formateador integrado de `lua_ls`, no hace falta stylua),
  eslint LSP y markdown LSP: fuera de P4 hasta OC aparte.

Lo implementa `install.sh` (P5): al promover el sandbox a `~/.config/nvim`
chequea/instala estas dependencias y corre `nvim --headless` para `vim.pack` y
`nvim-treesitter`.

### Matriz por plataforma (`install.sh`; verificada: Ubuntu A5.2/A5.3, Alpine A5.4, Termux A5.5)

| Pieza | Ubuntu 26.04 x86_64 | Alpine 3.23 i686 (`n150`) | Termux aarch64 |
|---|---|---|---|
| Base sistema | `apt`: git curl tar gzip build-essential fzf ripgrep nodejs npm (sudo) | `apk`: git curl tar gzip build-base fzf ripgrep nodejs npm (doas/sudo) | `pkg`: git curl tar gzip clang make fzf ripgrep nodejs npm |
| Neovim ≥0.12 | tar oficial 0.13.0 en `~/.local/opt/nvim-linux-x86_64` + symlink `~/.local/bin/nvim` | APKs edge `neovim-0.12.2-r1` + `tree-sitter-0.27.1-r0` en `~/.local/opt/nvim` con wrapper `LD_LIBRARY_PATH` | `pkg install neovim` (0.12.6/0.13.0) |
| tree-sitter CLI | gz 0.27.3 en `~/.local/bin` | `apk tree-sitter-cli` 0.25.10 (v3.23) | `pkg tree-sitter` 0.27.3 |
| Python LSP | uv 0.11.16 + `uv tool` pyright 1.1.414, ruff 0.17.8 (`UV_TOOL_BIN_DIR=~/.local/bin`) | `apk ruff` 0.14.6 + pyright 1.1.414 npm global | `pkg ruff` 0.17.8 + pyright 1.1.414 npm global |
| LSPs web/TS/shell/YAML/emmet | npm global `--prefix ~/.npm-global` con pins (typescript 6.0.2, ts_ls 6.1.0, vscode-langservers 4.10.0, bashls 5.8.1, yamlls 2.0.0, emmet 2.8.0) | npm global `--prefix ~/.npm-global` con pins | npm global `--prefix ~/.npm-global` con pins |
| taplo | gz 0.10.0 en `~/.local/bin` | `apk taplo` 0.10.0 | `pkg taplo` 0.10.0-3 |
| lua-language-server | tar 3.19.4 en `$CONFIG/bin/lua-language-server` (sha256) | `apk lua-language-server` 3.15.0 (PATH) | `pkg lua-language-server` 3.19.4 (PATH) |

Pins sha256 de descargas Ubuntu (A5.2): nvim tar `c5729f72f4e1928b5a986237f6b9e0751471724734389c3d6110dab857a805a0`,
tree-sitter gz `7e2749220beb2aa6cfdde777b71539bd6dfbbcaf6ad5ecf5c2fe19eeeabb2c6e`,
uv tar `74947fe2c03315cf07e82ab3acc703eddef01aba4d5232a98e4c6825ec116131`,
taplo gz `8fe196b894ccf9072f98d4e1013a180306e17d244830b03986ee5e8eabeb6156`,
LuaLS tar `a43117ea088ff99c5b312e57c2d491d5fe4d31c9014550778d95aee1e356a558`.
`lua/core/lsp.lua` usa `$CONFIG/bin/lua-language-server/bin/lua-language-server`
si es ejecutable; si no, `lua-language-server` del `PATH`.

## Concepto de uso (en palabras del usuario, 2026-12-22 — no literal)

Tres entradas, una sola experiencia IDE:

1. `nvim` a pelado → bienvenida con comandos útiles y navegación (abrir
   carpeta/archivo, buscar, ayuda de atajos), sin abrir un buffer vacío mudo.
2. `nvim <archivo>` → el archivo se ve **formateado y estilizado según su tipo**:
   código con colores/indentación por lenguaje, texto cómodo de leer.
3. `nvim <carpeta>` → se aterriza en el proyecto: árbol/navegación del proyecto.

Y por tipo de archivo, dos modos al escribir/leer:

- **Escribir**: el contenido se denota en el propio buffer (un título se ve
  título, una lista se ve lista, el código se ve código), listo para editar.
- **Leer/preview** (un atajo, la tecla se define al descomponer): el mismo
  archivo se ve renderizado para lectura. Crítico en Markdown: escribir en
  modo denotado ↔ apretar el atajo y verlo formateado, como documento.

La ayuda es contextual mientras escribís (ejemplo del usuario: en Python,
`from flask import F` + ayuda que muestra lo que exporta `flask` que empieza
con `F`). Eso es completion/hover de LSP: requiere el servidor del lenguaje
**y** que el paquete exista en el entorno del proyecto (pyright no inventa
imports que no están instalados).

**IA: explícitamente diferida.** Recién cuando lo anterior esté funcionando y
verificado se pasa a la IA (split/chat). Nada de IA compite con este núcleo.

Formatos a cubrir (lista del usuario + verificados en sus proyectos
`~/Dev`/`~/Documents` sin dependencias: py 216, md 87, js 58, txt 27, lua 27,
css 21, sh 17, html 9, toml 7 — ej. `pyproject.toml` en sus proyectos Python):
python, javascript, typescript, html, css, bash, markdown, lua, texto plano,
json, **yaml/yml, toml** (en `pyproject.toml` y config en general) y, como
lectura sin LSP por ahora, **csv/xml/svg** (datos y web). `.mq5` aparece en
Trading (4 archivos) pero queda fuera: el stack de esta config lo excluyó y
no hay LSP para eso en el plano.

## Necesidades reales por pieza (general, sin descomponer en átomos aún)

### P0 — Arranque en sandbox (aprobado 2026-12-22; un átomo por turno)

Entorno de corrida/verificación (aislado, dentro del sandbox):

```bash
export XDG_CONFIG_HOME=/home/braiidev/Dev/_keys NVIM_APPNAME=_sandbox_
export XDG_DATA_HOME=/home/braiidev/Dev/_keys/_sandbox_/.data
export XDG_STATE_HOME=/home/braiidev/Dev/_keys/_sandbox_/.state
```

- [x] A0.1 Esqueleto `_sandbox_/init.lua` + `_sandbox_/lua/core/init.lua`:
      leader=`Space`, number, relativenumber, scrolloff=8, ignorecase+smartcase,
      undofile → PASS inicial 2026-12-22 (exit 0). **Corregido el mismo día**
      tras definirse el mapa v1: leader=`coma` y opciones completas del backup
      (`core/options.lua` sin colorscheme: tabstop/shiftwidth=2, expandtab,
      termguicolors, cursorline, splitbelow/right, clipboard=unnamedplus,
      signcolumn=yes, foldlevel=0, auto/smartindent, indentkeys-custom).
      PASS corrección: `leader=[,] … clipboard=unnamedplus tabstop=2 …`, exit 0.
- [x] A0.2 `nvim <carpeta>` abre el explorador nativo (`netrw`, sin plugins) →
      `nvim --headless /tmp/opencode/prueba/ +'lua print(vim.bo.filetype)' +qa` → `netrw`
      PASS 2026-12-22 con contingencia: nvim 0.13 abre la carpeta como buffer
      `directory` vacío; autocmd `BufEnter` en `lua/core/init.lua` la deriva a
      `:Explore`. Salida: `filetype=[netrw]`, líneas `ejemplo.py`/`nota.txt`, exit 0.
- [x] A0.3 `nvim` a pelado abre bienvenida con comandos útiles del mapa v1
      (p. ej. `,e` explorar; ayuda `,h` llega en P1); con archivo no aparece →
      contenido del buffer headless contiene la línea de bienvenida.
      PASS 2026-12-22: `lua/core/welcome.lua` (scratch solo-lectura, centrado,
      `q` local restaura opciones de ventana y deja buffer vacío editable) +
      require en `core/init.lua`. Comandos listados: solo los que existen hoy
      (`:Explore`, `:e`, `:help`, `:qa`); `,e`/`,h` se listan cuando existan.
      Comando: `nvim --headless +'lua vim.api.nvim_exec_autocmds("VimEnter", {})'
      +'lua print(table.concat(vim.api.nvim_buf_get_lines(0,0,-1,false), "\n"))' +qa`
      (VimEnter se dispara a mano: `+cmd` corre antes que VimEnter) → contiene
      `bdev sandbox`, exit 0. Regresión: con archivo `name=[.../ejemplo.py]`;
      con carpeta `ft=[netrw] name=[.../prueba/]`, exit 0. `q`:
      `buftype=[] modifiable=true number=true relativenumber=true cursorline=true`.
- [x] A0.4 `nvim <archivo>` abre ese archivo y no la bienvenida →
      `+'lua print(vim.api.nvim_buf_get_name(0))' +qa` → ruta del archivo.
      PASS 2026-12-22 cubierto por la regresión de A0.3 (VimEnter disparado a
      mano): `name=[/tmp/opencode/prueba/ejemplo.py] lineas=2`, exit 0. Sin
      código nuevo: el átomo no podía fallar.

### P1 — Estética, bienvenida y ayuda
- Necesito: con `nvim` a pelado, una bienvenida con comandos útiles y
  navegación (sin alpha decorativo: la bienvenida ES la ayuda); tema oscuro
  propio aplicado al abrir (flatline); y descubrir atajos sin memorizarlos
  (`:KeymapHelp`).
- Con `nvim <carpeta>` aterrizar en el proyecto (árbol del proyecto, ver P2);
  con `nvim <archivo>` abrir directo ese archivo ya estilizado (ver P3).
- Decisión cerrada: **solo flatline** (sin plugin de tema; fallback built-in).
  OC-1 resuelta: no Catppuccin ni TokyoNight por ahora.
- [x] A1.1 tema flatline aplicado al abrir (sin plugin de tema) →
      `colors/flatline.lua` copiado del backup y limpiado (queda un solo
      `DiffAdd`) + `vim.cmd.colorscheme("flatline")` en `core/init.lua`.
      PASS 2026-12-22: `colors=flatline Normal.bg=1a1d23`, exit 0; regresión
      bienvenida (`bdev sandbox`) sigue pasando.
- [x] A1.2 keymaps base (sin plugins): familias CRUD en `core/keymap.lua`
      (ventanas, buffers, tabs, terminal, edición) + `timeoutlen=300` y guard
      netrw en `core/init.lua`. Zoom `,z` con tab transitoria (maximiza y
      restaura). Mapas de piezas inexistentes escritos y comentados.
      PASS 2026-12-22:
      `nvim --headless +'lua print(maparg("<C-s>","i"), maparg("<C-h>","n"), maparg(",bc","n"), maparg(",wx","n"), maparg(",tc","n"), maparg("jk","i"))' +qa`
      → todos `ok`, exit 0; `,ff`/`,ld`/`,ga`/`,h`/`<F5>` comentados; zoom
      `2 ventanas/1 tab → 1/2 → 2/1`; bienvenida sigue pasando.
      Ajuste 2026-12-22: `<Esc>` en terminal vuelve a modo normal
      (`<C-\><C-n>`, no se manda al programa); `,tc` queda enfocado en la
      terminal, `,tp/tj/tw` vuelven al buffer anterior. PASS:
      `maparg("<Esc>","t")` = `<C-\><C-N>`; `,tc` → `bt=[terminal]`;
      `,tp` → ventana actual = original, `bt=[]`, exit 0.
- [x] A1.3 `:KeymapHelp` generado desde `desc` (en PLAN figuraba como A1.2;
      se corre por la dependencia de `desc`). `core/keymap_help.lua` registra
      cada mapa activo (keymap.lua mapea con `M.map`), define el comando
      PascalCase y abre una ventana flotante agrupada por familia; `q` cierra.
      `,h` activo. PASS 2026-12-22: `exists(":KeymapHelp")=2`; abre flotante
      (`relative=editor`) con secciones Globales/Ventanas/Buffers/Tabs/Terminal/
      Generales/Insert/Visual; `,h` aparece y los pendientes (`Buscar: archivos`,
      `Recargar config`) no; `q` cierra (2→1 ventanas), exit 0.

### P2 — Navegación del proyecto (decisiones aprobadas 2026-12-24)
- Necesito: buscar archivos por nombre y texto en el proyecto (`rg` ya está),
  navegación del proyecto, y barra de estado que diga archivo/modo/git.
- Decisiones cerradas (revisión de `PLAN.md` A2):
  - **A2.1 `fzf-lua`** vía `vim.pack` (`fzf 0.57.0` ya instalado [verificado],
    sin `plenary`). Alternativa **nativo puro** (`:find`, `:grep`, `:b`,
    `:oldfiles`, `wildmenu`) documentada en `core/find.lua` pero **NO implementada**.
    Detrás de `core/find.lua` para poder cambiar adaptador sin tocar keymaps.
  - **A2.2 nativo**: netrw, ya activo en `,e` y `nvim <carpeta>` (A0.2).
    Descartados nvim-tree+devicons (desactiva netrw y obliga a tocar `,e` y
    `core/init.lua`), oil.nvim y mini.files. Cero código nuevo.
  - **A2.3 opción [b]**: `statusline` nativo como skeleton
    (`laststatus=3`, `core/statusline.lua` con `draw()`), más branch/estado git
    async con `jobstart` en la barra; estilos después en `colors/flatline.lua`
    sin tocar la lógica. Sin lualine ni gitsigns. Hunks en `signcolumn` y
    comandos `,g…` se evalúan en pieza aparte.
  - **IDEA A2.4 (NO implementar)**: tab status bar arriba (tabline mejorada
    sobre la nativa, con número/nombre de tab y quizá buffer activo), para
    cuando `,w…` se use mucho. Queda registrada como idea, sin átomo ni código.
  - **Sugerencia 2026-12-24 (resuelta en A2.5)**: `,e` (`Lexplore`) abre al
    25% del ancho (`:25Lexplore`), no al 50% por defecto. Sin plugin ni estado
    global (`g:netrw_winsize` intacto).
- Átomos:
  - [x] A2.1 `vim.pack` + `fzf-lua` + adaptador `core/find.lua` + mapas `,ff/fg/fb/fh/fr`
        (`,fl` queda comentado hasta LSP) → PASS 2026-12-24:
        `FzfLua=2 files=function ff=<Lua 87: ~/Dev/_keys/_sandbox_/lua/core/find.lua:16> fg=<Lua 89: ...:17>`,
        exit 0. Regresión: bienvenida y `:KeymapHelp` con sección `Buscar` intactas;
        `nvim-pack-lock.json` fija la revisión del plugin (sin ruta de máquina).
        Probado en UI por el usuario 2026-12-24: `,ff` y fzf en general OK.
  - [x] A2.2 netrw nativo sin cambios (ya verificado en A0.2: `filetype=[netrw]`, `,e` = `:Lexplore`).
  - [x] A2.3 `core/statusline.lua` + branch git async → `nvim --headless +'lua print(vim.o.laststatus, type(require("core.statusline").draw))' +qa`
        → `3 function`, exit 0. Funcional (PASS 2026-12-24):
        `ST= NORMAL  TODO.md markdown                               git:master [M]  0:1  0%`,
        exit 0; sin git y regresiones `welcome=true sin_git=true buscar=true`, exit 0.
  - [x] A2.5 `,e` = `:25Lexplore<CR>` (ancho 25%, toggle intacto) → PASS
        2026-12-24: `cols=120 win=1001 ft=netrw width=30` (25%), exit 0;
        segundo `,e` cierra (`opened=1 cerrado=true`), `:KeymapHelp` lista
        `Explorador on/off (25%)`, exit 0.

### P3 — Edición por lenguaje (escribir ↔ leer)
- Necesito: resaltado/indentación correctos en Python, JS/TS/TSX, Lua, HTML,
  CSS, JSON, YAML, bash, TOML, texto plano y Markdown; y autocompletado con
  snippets mientras escribo.
- Markdown en dos modos: al **escribir**, el buffer denota cada pieza (títulos,
  listas, código) sin salir del archivo; con **un atajo** se activa el modo de
  lectura/preview renderizado del mismo documento, y se vuelve al escribir.
  El render en el buffer (conceal) cubre el modo escribir; el modo lectura se
  descompone al abrir la pieza (plugin de render vs preview en split).
- Resaltado: `nvim-treesitter` (`main`) vía `vim.pack` con parsers python,
  javascript, typescript, tsx, lua, html, css, json, yaml, bash, toml,
  markdown + markdown_inline (`cc`/`make` [verificado]).
- Decisiones aprobadas 2026-12-24 (opción [a] en ambas):
  - **OC-2 = `blink.cmp` v1.10.2** vía `vim.pack`, `fuzzy.implementation='lua'`
    (sin `cargo`/`rustc` [verificado]), fuentes LSP/buffer/cmdline/snippets
    incluidas + `vim.snippet` nativo [verificado].
  - **Markdown = `render-markdown.nvim` v8.15.0** vía `vim.pack`, toggle con
    `,m` sobre el mismo buffer (`:RenderMarkdown toggle`); depende de los
    parsers `markdown`/`markdown_inline` de P3.1, sin binario externo.
- Átomos:
  - [x] P3.1 `nvim-treesitter` (`main`) + 16 entradas (13 parsers + `ecma`,
    `jsx`, `html_tags` de queries), `core/treesitter.lua` (FileType → start +
    indentexpr) → PASS 2026-12-24: `TSInstall=2 installed=16`, exit 0;
    los 15 filetypes (incl. `sh→bash`, `javascriptreact→javascript`,
    `typescriptreact→tsx`) con `hl=true indent=ts`, `ALL_OK=true`, exit 0;
    regresiones `welcome=true ff=2 keymap_e=true help=true`, exit 0.
  - [x] P3.2 `blink.cmp` `v1.10.2` vía `vim.pack` (rev fijada en
    `nvim-pack-lock.json`), `fuzzy.implementation='lua'`, defaults con fuentes
    `lsp,path,snippets,buffer` + `cmdline`, `vim.snippet` nativo (`default`)
    → PASS 2026-12-24: `fuzzy=lua`, `menu_visible=true items=2`
    (`hola_mundo|hola` desde buffer), `cspace=true`, `buf_insert_maps=12`,
    `snippet_active=true snippet_text=hola(nombre) snippet_jumped=5`, exit 0;
    regresiones `welcome=true ff=2 TSInstall=2 BlinkCmp=2 keymap_e=true
    help=true`, exit 0."
  - [x] P3.3 `render-markdown.nvim` `v8.15.0` vía `vim.pack` (rev fijada),
    `enabled=false` (arranca en escritura), `render_modes={'n','c','t'}`, `,m` =
    `:RenderMarkdown toggle<CR>` sobre el mismo buffer → PASS 2026-12-24:
    `RenderMarkdown=2`, `inicial=false render_marks=0`, `ida=true render_marks=4
    mismo_buffer=true`, `vuelta=false render_marks=0 mismo_buffer=true`,
    `keymap_m=:RenderMarkdown toggle<CR>`, `help=true`, exit 0; regresiones
    `welcome=true ff=2 TSInstall=2 BlinkCmp=2 RenderMarkdown=2 keymap_e=true
    help_m=true`, exit 0."

### P4 — Inteligencia de lenguaje (LSP), lint y formato (aprobado y completado 2026-12-25)
- Necesito por lenguaje: diagnóstico en el editor, ir a definición, referencias,
  renombrar, hover y code-actions; más formato al guardar en el lenguaje del buffer.
- Ayuda contextual al escribir (el caso `from flask import F`): al tipear el
  import, la ayuda/completion muestra lo que el paquete instalado exporta.
  Requiere servidor LSP + el paquete instalado en el entorno del proyecto;
  sin el paquete, el servidor no puede resolver el import (no es magia del editor).
- Estado real de binarios `[verificado 2026-12-25]`:
  - Python: faltan `pyright` y `ruff` (PyPI: 1.1.414 / 0.17.8; Python 3.14.4,
    node 23.11).
  - JS/TS: falta `typescript-language-server` (npm 6.1.0; `typescript` 6.0.2 ya
    está global); `eslint` y `prettier` 3.5.3 presentes pero no se usan como LSP
    en esta pieza.
  - Lua: `/usr/bin/lua-language-server` sigue roto (wrapper a ruta inexistente);
    release oficial 3.19.4 `lua-language-server-3.19.4-linux-x64.tar.gz` disponible.
  - Web/shell/datos: falta `vscode-langservers-extracted` (4.10.0: html, css,
    json, markdown), `bash-language-server` (5.8.1), `yaml-language-server`
    (2.0.0), `@taplo/cli` (0.7.0, TOML); `emmet-language-server` 2.8.0 ya está.
  - Ausentes y **no** se instalan sin OC aparte: `eslint` LSP, markdown LSP,
    `shfmt` (formato bash), `nvim-lspconfig`; `stylua` no hace falta porque
    `lua_ls` trae formateador integrado (verificado en A4.6).
- Decisiones propuestas (pendientes de aprobación):
  - **LSP nativo sin `nvim-lspconfig`**: `vim.lsp.config` + `vim.lsp.enable`
    (probado `[verificado]`: registra config y habilita sin plugin) en
    `lua/core/lsp.lua`; capabilities con soporte de snippets para blink.cmp;
    `vim.diagnostic.config` con virtual_text/signs/underline. `K` hover y
    `[d`/`]d` nativos se conservan; se descomentan los mapas `,ld/lD/li/lt/lR/
    lr/la/lf/lx` y `,fl` (símbolos, fzf-lua) ahora que hay LSP.
  - **Formato al guardar nativo por LSP** (`BufWritePre` → `vim.lsp.buf.format`
    sólo si algún cliente del buffer anuncia `textDocument/formatting`, timeout):
    ruff en Python; ts_ls en JS/JSX/TS/TSX; html/css/json/yaml/taplo en su ft.
    Sin `conform.nvim` ni prettier CLI nuevo. Bash queda sin formateador
    automático (shfmt ausente) y guardar ahí no debe fallar ni cambiar el
    archivo; Lua sí se formatea con el formateador integrado de `lua_ls`
    (verificado en A4.6, sin stylua). Si preferís `conform.nvim` + prettier como
    decía `PLAN.md`, hay que decirlo antes de A4.6 (suma 1 plugin y ~15–30 min).
  - **Instalaciones** (requieren OK explícito; no se toca `/usr/bin/`):
    `pip3 install --user pyright==1.1.414 ruff==0.17.8`;
    `npm install -g typescript-language-server@6.1.0 vscode-langservers-extracted@4.10.0 bash-language-server@5.8.1 yaml-language-server@2.0.0 @taplo/cli@0.7.0`;
    LuaLS 3.19.4 prebuilt en `_sandbox_/bin/lua-language-server/` (gitignorado,
    ruta resuelta con `stdpath('config')`, sin ruta de máquina).
  - **Alcance**: Python, JS/TS/TSX, Lua, HTML, CSS, JSON, YAML, TOML y bash.
    Markdown sigue sólo con render-markdown (sin LSP); eslint LSP y formato
    bash/Lua van a `Siguientes`. `from flask import F` se probará con un módulo
    local del proyecto de prueba; no se instala flask.
- Átomos (un commit + PASS + `Verify:` cada uno; ninguno ejecutado aún):
  - [x] A4.0a Python: `pyright` + `ruff` instalados con
        `uv tool install pyright==1.1.414` y `uv tool install ruff==0.17.8`
        (desvío del `pip3 --user` aprobado: PEP 668 lo bloquea; uv ya estaba
        en `~/.local/bin` y aísla en `~/.local/share/uv/tools`) → PASS
        2026-12-25: `pyright 1.1.414` exit 0, `ruff 0.17.8` exit 0; ambos en
        `~/.local/bin` (también `pyright-langserver`). Versiones registradas
        en Dependencias externas.
  - [x] A4.0b Node (npm): instalados `typescript-language-server@6.1.0`,
        `vscode-langservers-extracted@4.10.0`, `bash-language-server@5.8.1`,
        `yaml-language-server@2.0.0` y `@taplo/cli@0.7.0` (`added 92 packages`
        en 9s; npm avisó de postinstall de core-js, no bloquea) → PASS
        2026-12-25: `command -v` encuentra
        `typescript-language-server vscode-html-language-server
        vscode-css-language-server vscode-json-language-server
        bash-language-server yaml-language-server taplo` (también
        `vscode-eslint-language-server` y `vscode-markdown-language-server`),
        exit 0; versiones `6.1.0 / 5.8.1 / 2.0.0 / taplo 0.9.0`, exit 0.
        Versiones registradas en Dependencias externas. Nota 2026-12-25:
        `@taplo/cli` se desinstaló en A4.5 porque su taplo 0.9.0 no trae LSP;
        lo reemplaza el binario oficial taplo 0.10.0 en `~/.local/bin`.
  - [x] A4.0c LuaLS real: release oficial 3.19.4 linux-x64 descargado y
        descomprimido en `_sandbox_/bin/lua-language-server/`; layout
        confirmado `bin/lua-language-server` + `main.lua`/`script`/`meta`;
        `/bin/lua-language-server/` agregado a `.gitignore` (no se toca
        `/usr/bin/lua-language-server`) → PASS 2026-12-25:
        `_sandbox_/bin/lua-language-server/bin/lua-language-server --version`
        → `3.19.4`, exit 0; sha256 del tar
        `a43117ea088ff99c5b312e57c2d491d5fe4d31c9014550778d95aee1e356a558`.
        Versión registrada en Dependencias externas.
  - [x] A4.0d Documentación de dependencias externas: `TODO.md` →
        Dependencias externas con qué es cada comando, cómo instalarlo
        (base/toolchain, tree-sitter CLI, uv pyright/ruff, npm global,
        LuaLS prebuilt con sha256, emmet), bloque de chequeo para el futuro
        `install.sh` y qué NO instala (plugins vim.pack, paquetes de proyecto,
        shfmt/stylua/eslint/markdown LSP); sin rutas de máquina (`~`, `$CONFIG`
        con `XDG_CONFIG_HOME`/`NVIM_APPNAME`) → PASS 2026-12-25: bloque de
        chequeo corrido en el sandbox sin ningún `FALTA:` y
        `lua-language-server --version` → `3.19.4`, exit 0.
  - [x] A4.1 esqueleto LSP + mapas: `lua/core/lsp.lua` con diagnósticos,
        capabilities (blink.cmp con defaults de nvim) y wildcard
        `vim.lsp.config('*')`; `require('core.lsp')` desde `init.lua` después
        de `plugins` (desvío del plan: blink.cmp debe estar cargado antes);
        `core/find.lua` suma `M.symbols`; mapas `,ld/lD/li/lt/lR/lr/la/lf/lx`
        y `,fl` descomentados con `desc` en español; `K` libre (hover nativo,
        se prueba con LSP en A4.7) y `[d`/`]d` nativos → PASS 2026-12-25
        (`nvim --headless -S /tmp/opencode/p41_test.lua`): `mapas_lsp_fl`,
        `find_symbols`, `diagnostico vt=true signs=true underline=true`,
        `capabilities_snippets`, `native_diag_jump`, `native_K_libre`,
        `help_lsp`, `help_buscar_simbolos`, `help_cierra`, `RESULT=PASS`, exit 0;
        regresiones `welcome=true ff=2 TSInstall=2 BlinkCmp=2 RenderMarkdown=2
        keymap_e=true help_m=true`, exit 0.
  - [x] A4.2 Python: configs `pyright` (root markers pyproject.toml,
        pyrightconfig.json, requirements.txt, setup.py, .git;
        typeCheckingMode basic) y `ruff` (`ruff server`; root markers
        pyproject.toml, ruff.toml, .ruff.toml, .git) en `core/lsp.lua`,
        habilitados con `vim.lsp.enable({'pyright','ruff'})` → PASS
        2026-12-25 (`nvim --headless /tmp/opencode/p42proj/prueba.py -S
        /tmp/opencode/p42_test.lua`, muestra con `variable_inexistente` y
        `pyproject.toml`): `OK pyright_attach`, `OK ruff_attach`,
        `OK diagnostico n=2 fuentes=Pyright,Ruff` (`Ruff F821` +
        `Pyright reportUndefinedVariable`), `RESULT=PASS`, exit 0; regresiones
        A4.1 `RESULT=PASS` y `welcome=true ff=2 TSInstall=2 BlinkCmp=2
        RenderMarkdown=2 keymap_e=true help_m=true`, exit 0.
  - [x] A4.3 JS/TS/JSON: `ts_ls` (`typescript-language-server --stdio`;
        JS/JSX/TS/TSX; root markers package.json, tsconfig.json, jsconfig.json,
        .git) y `jsonls` (`vscode-json-language-server --stdio`; json/jsonc;
        mismos markers) en `core/lsp.lua`, habilitados con `vim.lsp.enable` →
        PASS 2026-12-25 (`nvim --headless -S /tmp/opencode/p43_test.lua`,
        proyecto `/tmp/opencode/p43proj` con package.json + tsconfig.json,
        `prueba.ts` con error de tipo/argumento/variable y `roto.json` con coma
        sobrante): `OK ts_ls_attach`, `OK ts_diagnostico n=3
        codes=2322,2345,2304`, `OK jsonls_attach`, `OK json_diagnostico n=1
        codes=516`, `RESULT=PASS`, exit 0; regresiones A4.1 `RESULT=PASS`,
        A4.2 `RESULT=PASS` y `welcome=true ff=2 TSInstall=2 BlinkCmp=2
        RenderMarkdown=2 keymap_e=true help_m=true`, exit 0.
  - [x] A4.4 Lua dogfood: `lua_ls` con cmd
        `stdpath('config') .. '/bin/lua-language-server/bin/lua-language-server'`
        (sin ruta de máquina), root markers `.luarc.json`/`.luarc.jsonc`/
        `.stylua.toml`/`stylua.toml`/`.git`, settings LuaJIT + globals vim +
        sin telemetry/third-party; habilitado con `vim.lsp.enable('lua_ls')` →
        PASS 2026-12-25 (`nvim --headless -S /tmp/opencode/p44_test.lua`):
        `OK binario_en_sandbox`, `OK lua_ls_dogfood`, `OK
        lua_ls_dogfood_cmd_sandbox`, `OK lua_ls_dogfood_init`, `OK
        lua_ls_attach_muestra`, `OK lua_diagnostico n=2
        codes=undefined-global,unused-local`, `RESULT=PASS`, exit 0 (cmd del
        cliente dentro de `_sandbox_/bin/`); regresiones A4.1/A4.2/A4.3
        `RESULT=PASS` y `welcome=true ff=2 TSInstall=2 BlinkCmp=2
        RenderMarkdown=2 keymap_e=true help_m=true`, exit 0.
  - [x] A4.5 Web/shell/datos: `html`, `cssls` (settings css/scss/less
        validate), `emmet_language_server` (ya instalado), `yamlls`,
        `bashls` y `taplo` (`taplo lsp stdio`) en `core/lsp.lua` → PASS
        2026-12-25 (`nvim --headless -S /tmp/opencode/p45_test.lua`, proyecto
        `/tmp/opencode/p45proj` con package.json): `OK muestra.html_html`,
        `OK muestra.html_emmet_language_server`, `OK muestra.html_diagnostico
        n=1 css-propertyvalueexpected` (CSS embebido en `<style>`),
        `OK estilo.css_cssls`, `OK estilo.css_diagnostico n=1
        css-propertyvalueexpected`, `OK config.yaml_yamlls`, `OK
        config.yaml_diagnostico n=2`, `OK script.sh_bashls`,
        `OK config.toml_taplo`, `OK config.toml_diagnostico n=1`, `RESULT=PASS`,
        exit 0. Desvíos: `@taplo/cli` 0.7.0 no trae LSP → desinstalado y
        reemplazado por binario oficial taplo 0.10.0 en `~/.local/bin` (docs
        actualizadas); `shellcheck` no está instalado (no estaba en las
        instalaciones aprobadas) → bashls engancha pero no publica
        diagnósticos; html-ls valida estilos/scripts embebidos, no sintaxis
        HTML. Regresiones A4.1/A4.2/A4.3/A4.4 `RESULT=PASS` y `welcome=true
        ff=2 TSInstall=2 BlinkCmp=2 RenderMarkdown=2 keymap_e=true help_m=true`,
        exit 0.
  - [x] A4.6 formato al guardar: autocmd `BufWritePre` en `core/lsp.lua` que
        llama `vim.lsp.buf.format` sólo si algún cliente del buffer soporta
        `textDocument/formatting` (timeout 5000, ignora buftype no vacío);
        `jsonls` con `init_options.provideFormatter=true` y settings de
        formato, `yamlls` con `yaml.format.enable=true`, `taplo` suma
        `pyproject.toml` a root markers, `lua_ls` formatea con su integrado →
        PASS 2026-12-25 (`nvim --headless -S /tmp/opencode/p46_test.lua`,
        fixtures en `/tmp/opencode/p46proj`): `.py` → `x = 1` / `def f(a, b):` /
        `return a + b`; `.js` → `function f(a, b) { return a + b }`; `.json`
        → indentado `"a": 1`; `.yaml` → `a: 1` / `b: [1, 2]`; `.toml` →
        `a = 1` / `b = 2`; `.sh` sin cambio; `.lua` → `local x = 1` /
        `print(x)`; `RESULT=PASS`, exit 0. Regresiones A4.1–A4.5
        `RESULT=PASS` y `welcome=true ff=2 TSInstall=2 BlinkCmp=2
        RenderMarkdown=2 keymap_e=true help_m=true`, exit 0. Nota: taplo no
        formatea si el buffer está fuera de un workspace (sin root marker).
  - [x] A4.7 navegación real: `.py` con `def saludar` + llamada `saludar()` →
        PASS 2026-12-25 (`nvim --headless -S /tmp/opencode/p47_test.lua`,
        proyecto `/tmp/opencode/p47proj` con pyproject.toml): `OK
        adjunto_pyright`, `OK adjunto_ruff`, `OK diagnosticos n=3
        fuentes=Pyright,Ruff`, `OK ld_definicion linea=1 texto=def
        saludar(nombre="mundo"):`, `OK K_hover` con `(function) def
        saludar(nombre: str = "mundo") -> str`, `OK ]d_siguiente linea=6`, `OK
        ]d_siguiente2 linea=10`, `OK [d_anterior linea=6`, `OK lx_loclist n=3
        lineas=6,10,10`, `OK fl_llama_symbols`, `OK fl_ventana_fzf`, `OK
        fl_sin_error errmsg=`, `RESULT=PASS`, exit 0; regresiones A4.1–A4.6
        `RESULT=PASS` y `welcome=true ff=2 TSInstall=2 BlinkCmp=2
        RenderMarkdown=2 keymap_e=true help_m=true`, exit 0. Prueba UI del
        usuario: OK 2026-12-25 (`,ld`, `K`, `]d`/`[d`, `,lx`, `,fl`).
- Presupuesto P4 (rangos, red puede estirar): A4.0a/b/c instalaciones 30–60
  min; A4.1 15–25; A4.2 20–35; A4.3 20–35; A4.4 15–25; A4.5 30–45; A4.6 20–35;
  A4.7 20–35 → **≈3–5 h** (el plano original daba 2–4 h para M4; se avisa si
  descargas/paquetes lo estiran).
- Riesgos: ruedas pyright/ruff en Python 3.14 (pyright usa node 23 ya presente);
  layout del tar de LuaLS; `yaml-language-server`/`@taplo/cli` en npm 11/node 23;
  doble diagnóstico pyright+ruff en Python (conviven; si molesta, se filtra al
  construir A4.2); los servidores usan el entorno del proyecto (sin flask
  instalado no hay magia en `from flask import F`); bash sin formateador
  automático hasta decidir shfmt (Lua sí se formatea con lua_ls).
- No incluye: `nvim-lspconfig`, `conform.nvim` (salvo que lo pidas en A4.6),
  eslint LSP, markdown LSP, shfmt, instalar paquetes de proyecto,
  tocar `/usr/bin/lua-language-server`.
- En pausa: sin OK a este plan y a las instalaciones no se ejecuta A4.0a.

### P5 — Instalación, bootstrap de Neovim y promoción (`install.sh`)
Plan aprobado 2026-12-25. Repo público `braiidev/my-nvim`, rama `main`
(`origin` ya configurado en `_sandbox_`; `mynvim` viejo no se toca).

- Resultado: `curl -fsSL https://raw.githubusercontent.com/braiidev/my-nvim/main/install.sh | sh`
  instala desde cero en Ubuntu 26.04 x86_64, Alpine 3.23 i686 (`n150`) y
  Termux 0.118 aarch64: repo, Neovim ≥0.12, dependencias de sistema (con
  prompt), dependencias de usuario, LSPs, plugins y parsers. Cualquier
  usuario (incluida esta máquina) instala con ese comando sobre lo que ya
  exista; `_sandbox_` queda como entorno de desarrollo.
- Matriz verificada por sondeo SSH (A5.0, 2026-12-25):
  - Ubuntu 26.04 x86_64: `apt` trae nvim 0.11.6 (<0.12) → fallback tar
    oficial Neovim v0.13.0 en `~/.local/opt/nvim` + symlink `~/.local/bin/nvim`.
  - Alpine 3.23.8 i686 (`n150`, `doas` pide password): nvim 0.11.7 en v3.23;
    edge community x86 trae `neovim-0.12.2-r1` y `tree-sitter-0.27.1-r0`
    (`libtree-sitter.so.0.27`). Probado en `/tmp`: extrayendo ambos APKs en
    user-space con `LD_LIBRARY_PATH`, `NVIM v0.12.2` corre sin tocar el sistema.
    `apk` v3.23 tiene nodejs 24.24, npm 11.11, build-base, uv 0.10.2, fzf,
    rg, tar, tree-sitter-cli 0.25.10, taplo 0.10.0, LuaLS 3.15.0, ruff 0.14.6;
    pyright no está → npm global.
  - Termux 0.118.3 aarch64: nvim 0.12.6 ya instalado (candidato 0.13.0-1),
    sin sudo; `pkg` tiene fzf 0.76, uv 0.14, tree-sitter 0.27.3, taplo
    0.10.0-3, LuaLS 3.19.4, ruff 0.17.8; pyright no → npm global.
    Node 24.18/npm 12.2/python 3.14/clang/make ya presentes.
- `install.sh` en `sh` POSIX (Alpine/Termux/Ubuntu), no bash:
  - `CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/${NVIM_APPNAME:-nvim}"`.
    Modo local si el script está en un checkout; modo piped (`curl | sh`)
    clona `BDEV_REPO_URL` (default `https://github.com/braiidev/my-nvim.git`,
    override `file://` para tests) rama `main`. Target existente: clone nuestro
    → `fetch` + `merge --ff-only`; vacío/ausente → clona; config/datos ajenos
    (config personal, clone viejo de `mynvim`, symlink, restos legacy en
    `$DATA/site/pack/*/start|parser|queries|after`) → muestra resumen (origen,
    commit, cambios, tamaño, plugins/parsers legacy) y pregunta por `/dev/tty`:
    conservar backup `.bak-<TS>` (recomendado/default sin TTY), eliminar
    (irreversible, sólo `E` explícito) o cancelar (exit 1). En clone propio
    nunca toca datos; `state/` y `cache/` quedan intactos; credenciales del
    origin se enmascaran al mostrar.
  - Detección plataforma/arquitectura; falla claro en combinación no soportada.
  - Preflight de sistema: arma lista de paquetes faltantes; muestra
    `Hay que instalar: A B C D E`; si hay sudo/doas avisa; pregunta por
    `/dev/tty` (porque el pipe ocupa stdin). Sí → `sudo apt-get` /
    `doas apk` o `sudo apk` / `pkg install`; no o sin TTY → imprime comandos
    exactos y sale 1. No usa sudo en Termux.
  - `nvim` ≥0.12: si existe y cumple, no reinstala; si falta o es <0.12,
    instala fallback por plataforma (Ubuntu tar oficial 0.13.0; Alpine APKs
    edge 0.12.2 + libtree-sitter; Termux `pkg install neovim`).
  - Dependencias user-space idempotentes: Ubuntu/glibc con pins de
    Dependencias externas (tree-sitter 0.27.3, uv + pyright 1.1.414/ruff
    0.17.8, npm globales, taplo 0.10.0, LuaLS 3.19.4 con sha256); Alpine/Termux
    usan paquetes nativos para taplo/LuaLS/ruff/tree-sitter y npm global
    (`~/.npm-global`) para pyright 1.1.414 + LSPs web. `core/lsp.lua`: `lua_ls`
    usa `$CONFIG/bin/...` si existe; si no, `lua-language-server` del PATH.
  - `PATH` del script incluye `~/.local/bin` y `~/.npm-global/bin`; si la
    shell del usuario no los tiene, imprime el `export PATH=...` sin editar
    `.bashrc`. `--help` documenta uso.
  - Bootstrap plugins/parsers: `nvim --headless` (una vez) para que `vim.pack`
    baje los 4 plugins fijados y treesitter instale los 13 parsers.
  - Chequeo final: binarios/versiones, nvim ≥0.12 y smoke headless
    (`welcome`, `ff`, `TSInstall`, `BlinkCmp`, `RenderMarkdown`, `keymap_e`,
    `help_m`); segunda pasada idempotente.
- Átomos:
  - [x] A5.1 `install.sh` base POSIX: `--help`, detección plataforma/arch,
    resolución `CONFIG`, modos local/piped con clone/update/guardas,
    preflight + lista de paquetes de sistema + prompt `/dev/tty` (sudo/doas/pkg;
    sí instala, no/sin TTY imprime comandos y sale 1), PATH/aviso → PASS
    2026-12-25 (`sh /tmp/opencode/p51_test.sh`, exit 0): `A exit=0` clone
    fresco desde `file://` head `761675b`, `Plataforma: ubuntu/x86_64`,
    `Neovim: NVIM v0.13.0 (OK >= 0.12)`, aviso `export PATH=`; `B exit=0`
    segunda pasada `Actualizando ... (ff-only)` + `Already up to date.`;
    `C exit=0` ff real `Updating bf98dc9..200e7d7 Fast-forward`; `D exit=1`
    directorio ajeno intacto (`no lo toco`); `E exit=1` sin fzf y sin TTY:
    `Hay que instalar: fzf`, `Aviso: se necesita SUDO`, `Sin TTY`,
    `sudo apt-get update` + `sudo apt-get install -y fzf`, sin clonar;
    `F exit=0` modo local clona desde checkout y mismo dir `sin clone/update`;
    `RESULT=PASS`, exit 0.
  - [x] A5.2 Ubuntu: fallback nvim 0.13.0 oficial + deps user-space con
    pins/sha256 + `core/lsp.lua` LuaLS desde PATH si no está en `$CONFIG/bin`
    → PASS 2026-12-25 (`sh /tmp/opencode/p52_test.sh`, exit 0): `PASO1 exit=0`
    en HOME/XDG temporal limpio sin nvim/uv/taplo del host; `Clonando
    file://...`, `Instalando Neovim 0.13.0`, tree-sitter 0.27.3, uv 0.11.16,
    pyright 1.1.414 + ruff 0.17.8 con `UV_TOOL_BIN_DIR=$LOCAL_BIN`, 6 paquetes
    npm con `--prefix ~/.npm-global`, taplo 0.10.0, lua-language-server 3.19.4
    en `$CONFIG/bin`, `Chequeo de binarios: OK`, sin `FALTA:`; `PASO2 exit=0`
    `Actualizando ... Already up to date`, sin `Instalando`/`Clonando`,
    sha256 de binarios sin cambios; `lsp_sin_bundled=[lua-language-server]` y
    `lsp_con_bundled=[.../bin/lua-language-server/bin/lua-language-server]`,
    `RESULT=PASS`. Pins sha256: nvim tar `c5729f72...`, tree-sitter gz
    `7e274922...`, uv tar `74947fe2...`, taplo gz `8fe196b8...`, LuaLS tar
    `a43117ea...`; versiones npm fijadas en install.sh.
  - [x] A5.3 Bootstrap: `nvim --headless` para plugins/parsers + chequeo final
    + README y Dependencias externas con matriz por plataforma → PASS
    2026-12-25 (`sh /tmp/opencode/p53_test.sh`, exit 0): `PASO1 exit=0`,
    `Bootstrap: plugins (vim.pack) y parsers (treesitter) con nvim --headless`,
    smoke `welcome=true ff=2 TSInstall=2 BlinkCmp=2 RenderMarkdown=2
    keymap_e=true help_m=true parsers13=13`, `Chequeo de binarios: OK`,
    `Instalación completa en ...`; 4 plugins en revs de `nvim-pack-lock.json`
    (`blink.cmp 78336bc...`, `fzf-lua eabc396...`, `nvim-treesitter e5761b2...`,
    `render-markdown.nvim b3d6a25...`); 13 parsers (`bash css html javascript
    json lua markdown markdown_inline python toml tsx typescript yaml`);
    `nvim --headless -c quit` independiente exit 0; `PASO2 exit=0` sin
    `Instalando`, `Actualizando ... Already up to date`, plugins y sha256 de
    parsers sin cambios, sin `Cloning into` ni `nvim-treesitter/install/`,
    `RESULT=PASS`. Desvío: el smoke usa archivo temporal `.lua` porque
    `nvim -S` sin extensión lo ejecuta como Vimscript (y agrega newline tras
    bootstrap). README.md y matriz por plataforma en Dependencias externas.
  - [x] A5.4 Alpine (`n150`): backend `doas apk` + nvim 0.12.2 edge bundle +
    npm pyright/LSPs + LuaLS/taplo/ruff/tree-sitter de apk → PASS 2026-12-26
    en `n150` (Alpine 3.23.8 i686) en HOME/XDG temporal limpio, `doas` con
    password del usuario: `Plataforma: alpine/i686`, `Hay que instalar:
    build-base tree-sitter-cli taplo lua-language-server ruff libintl luajit
    libluv unibilium utf8proc libuv jemalloc lua5.1-lpeg`, `Instalando Neovim
    0.12.2-r1 + libtree-sitter desde APKs edge`, `Neovim: NVIM v0.12.2 (OK >=
    0.12)`, npm global pyright 1.1.414 + 8 LSPs (`added 162 packages`),
    `Chequeo de binarios: OK`; 4 plugins en revs de `nvim-pack-lock.json`,
    13 parsers compilados con `tree-sitter-cli` 0.25.10, smoke `welcome=true
    ff=2 TSInstall=2 BlinkCmp=2 RenderMarkdown=2 keymap_e=true help_m=true
    parsers13=13`, `EXIT=0`; segunda pasada `EXIT=0`, `Actualizando ...
    Already up to date`, sin `Instalando`/`Clonando`/`nvim-treesitter/install`,
    plugins y sha256 de 13 parsers sin cambios. Desvío: el APK edge de nvim
    sólo trae `usr/bin/nvim` y runtime; se agregan libs musl por `apk`
    (`libintl/luajit/libluv/unibilium/utf8proc/libuv/jemalloc/lua5.1-lpeg`)
    y `libtree-sitter.so.0.27` va en el bundle user-space con wrapper
    `LD_LIBRARY_PATH`.
  - [x] A5.5 Termux (`termux` por SSH): backend `pkg` sin sudo + npm
    pyright/LSPs + LuaLS/taplo/ruff/tree-sitter/fzf de pkg → PASS 2026-12-26
    en Termux 0.118.3 aarch64 en `$PREFIX/tmp`/HOME temporal, dos pasadas:
    `Plataforma: termux/aarch64`, `Hay que instalar: fzf taplo
    lua-language-server ruff`, `pkg update && pkg install -y`, clon local,
    `Neovim: NVIM v0.12.6 (OK >= 0.12)`, npm global pyright 1.1.414 + 8 LSPs
    (`added 162 packages`), `Chequeo de binarios: OK`; 4 plugins en revs de
    `nvim-pack-lock.json`, 13 parsers compilados con `tree-sitter` 0.27.1,
    smoke `welcome=true ff=2 TSInstall=2 BlinkCmp=2 RenderMarkdown=2
    keymap_e=true help_m=true parsers13=13`, `EXIT=0`; segunda pasada exit 0,
    `Actualizando ... Already up to date`, sin `Instalando`/`Clonando`, plugins
    y sha256 de 13 parsers sin cambios. Nota: la prueba usó el repo por
    snapshot local; la instalación real vía `curl` se valida en A5.7.
  - [x] A5.6 Convivencia con config/datos viejos: aviso con resumen de lo
    existente + prompt backup/eliminar/cancelar por `/dev/tty` (sin TTY:
    backup), README con restauración → PASS 2026-12-26
    (`sh /tmp/opencode/p56_test.sh`, exit 0, `RESULT=PASS`, 54 checks):
    fixture con clone viejo de `mynvim` + 2 plugins legacy en `site/pack/
    bdev/start` + parser + queries: sin TTY muestra resumen (origen, commit,
    cambios, tamaño, plugins/parsers/queries) y conserva backup
    `.bak-<TS>` de config y datos (íntegros, HEAD viejo), clona `my-nvim`,
    instala deps user-space, smoke `welcome=true ... parsers13=13`, 4
    plugins en revs del lock, 13 parsers; segunda pasada sin migración,
    backup ni instalación, `Already up to date`, parsers con sha256 iguales;
    con TTY `C` cancela (exit 1, config/datos intactos, sin clone/backup),
    `E` elimina irreversible y `B` respalda; credenciales en origin
    enmascaradas (`https://***@github.com/...`). README con restauración.
  - [x] A5.7 Publicar commits en `origin/main` y validar `curl
    .../main/install.sh | sh` real → PASS 2026-12-26 en 4 entornos, dos
    pasadas idempotentes cada uno (`Already up to date`, sin `Instalando`/
    `Clonando`/`nvim-treesitter/install`, 4 plugins en revs del lock, 13
    parsers, smoke `welcome=true ff=2 TSInstall=2 BlinkCmp=2 RenderMarkdown=2
    keymap_e=true help_m=true parsers13=13`):
    - Lenovo (Ubuntu 26.04 x86_64, sobre lo existente): `NVIM v0.13.0`,
      `Chequeo de binarios: OK`, `Instalación completa en
      /home/braiidev/.config/nvim`; origen `my-nvim` @ `67ee7f9`, sin backups,
      `_sandbox_` intacto, `nvim --headless -c quit` exit 0.
    - `n150` (Alpine 3.23.8 i686, `doas`): `Hay que instalar: ...` (apk),
      `NVIM v0.12.2`, `Instalación completa en /home/homelab/.config/nvim`.
    - Termux (0.118.3 aarch64, `pkg`): `NVIM v0.12.6`, `Instalación completa
      en /data/data/com.termux/files/home/.config/nvim`.
    - `server` (Ubuntu 26.04 x86_64, config vieja `mynvim`): `Hay que
      instalar: fzf ripgrep` (sudo), muestra resumen (`https://***@github...
      @ d6e2c75 (cambios locales: 9)`, 13 plugins legacy), elige `b`,
      `Backup de config: ~/.config/nvim.bak-20261226-100323` y `Backup de
      datos: ~/.local/share/nvim.bak-20261226-100323` (integridad: HEAD
      `d6e2c75`), `NVIM v0.12.1`, `Instalación completa`, `nvim --headless -c
      quit` exit 0. Nota: npm en Ubuntu avisa `EBADENGINE` para
      typescript-language-server@6.1.0 con node 22.22.1 (no bloquea).
    Sin estado de esas máquinas en el repo. Prueba UI del usuario en Lenovo
    pendiente.
- Presupuesto P5: A5.1 25–40 min; A5.2 35–55; A5.3 25–40; A5.4 30–50;
  A5.5 25–40; A5.6 20–35 → **≈2,5–4,5 h** + descargas y pruebas en máquinas.
- Riesgos: URLs de APKs edge fijadas pueden cambiar de versión (si desaparecen,
  actualizar pin); tree-sitter-cli 0.25.10 de Alpine con nvim 0.12.2 a validar
  en A5.4; `doas` de `n150` pide password (lo escribe el usuario); npm global
  en Alpine/Termux con prefix `~/.npm-global`; descargas repetidas si se corta
  la red.
- No incluye: `shellcheck`, `shfmt`, eslint/markdown LSP, paquetes de proyecto,
  editar `.bashrc`, actualizar Alpine a edge, tocar `mynvim` viejo, IA.
- P7 (gestor dentro de la config): alcance a definir aparte; no se mezcla con
  P5/P6 (por ahora `vim.pack` sigue siendo el gestor de plugins).

### P6 — Autoactualización de la config (aprobado 2026-12-26)

- [x] A6.1 Fetch async al iniciar (throttle 24h) + aviso statusline/notify +
  `:MyNvimUpdate` (pull ff-only, dirty-guard, `:restart`) → PASS 2026-12-26
  (`sh /tmp/opencode/p61_test.sh`, exit 0, `RESULT=PASS`): fixture con repo
  bare temporal + clone en `xdg/nvim` + commit nuevo en `origin/main`;
  `:MyNvimUpdate` existe (exists=2), `check_sync` detecta `AVAIL=1`,
  `indicador=' ↑1'` y `statusline.draw()` lo incluye, throttle 24h evita
  segundo fetch (`THROTTLED_STARTED=false`), throttle vencido hace fetch async
  y notifica `Nueva actualización disponible (1 commits). Para actualizar:
  :MyNvimUpdate`, `update()` hace pull ff-only (HEAD pasa al commit nuevo,
  `vers.txt=v2`, `AVAIL=0`, indicador vacío), árbol sucio no actualiza
  (`cambios locales`), al día responde `ya está en la última versión`, y
  `:restart` real con UI en pty reinicia y reanuda. README «Actualización».
- [x] A6.2 Sincronizar plugins tras actualizar si cambia
  `nvim-pack-lock.json` → PASS 2026-12-26 (`sh /tmp/opencode/p62_test.sh`,
  exit 0, `RESULT=PASS`): config fixture con plugins locales `file://`
  (pluginA/pluginB en rev1), remote de config avanza a lockfile nuevo (pluginA
  rev2 + pluginC nuevo); `update({restart=false})` hace pull, detecta cambio
  de `nvim-pack-lock.json`, ejecuta hijo `nvim --headless` con
  `vim.pack.update(nil, {force=true, target='lockfile'})`: pluginA pasa a
  rev2, pluginB queda rev1, pluginC se instala rev1, árbol del fixture queda
  limpio (`git status --porcelain` vacío) y HEAD del config actualizado. API
  `vim.pack.update(..., {target='lockfile'})` verificada también en n150
  (nvim 0.12.2) y Termux (0.12.6). Si el hijo falla, avisa y sugiere
  `:packupdate ++lockfile` + `:restart`.

### P7 — `:MyNvim`, panel de config y bienvenida (aprobado 2026-12-26)

- [x] A7.1 Dispatcher `:MyNvim` (`status`, `restart`, `update`, `health`) +
  `<F5>` → `:MyNvim restart` + alias `:MyNvimUpdate` + aviso con
  `:MyNvim update` → PASS 2026-12-26 (`sh /tmp/opencode/p71_test.sh`, exit 0,
  `RESULT=PASS`): `:MyNvim` exists=2, completions
  `health,restart,status,update`, `status_lines()` con HEAD/plugins/parsers,
  `health_lines()` con `[OK] nvim/git/plugins/parsers`, `<F5>` mapeado a
  `:MyNvim restart<CR>`, subcomando desconocido avisa y devuelve false,
  `:MyNvim restart` real en pty reinicia y reanuda, alias `:MyNvimUpdate`
  conservado.
- [x] A7.2 `core/settings.lua` + `:MyNvim config` (panel flotante nativo:
  temas, number/relativenumber, búsqueda, edición, ventanas, MyNvim; aplicar
  en vivo, persistir en `stdpath('state')/my-nvim/settings.json`, reset) →
  PASS 2026-12-26 (`sh /tmp/opencode/p72_test.sh`, exit 0, `RESULT=PASS`):
  defaults aplicados (flatline, number/relativenumber, hlsearch off, tab 2),
  completions incluyen `config`, `set()` persiste y aplica en vivo
  (number=false, theme=habamax, hlsearch=true, tabstop=4, clipboard none→`''`),
  valor inválido rechazado, nueva sesión recarga settings, panel flotante abre
  con secciones/hint, `j`+Espacio togglea number, `k`+`l` cicla tema a
  habamax, `r` resetea a defaults, `q` cierra, `update_check=false` evita
  fetch.
- [x] A7.3 Bienvenida rediseñada (dashboard con cabecera/versión/HEAD/update,
  secciones y colores flatline) + `:MyNvim welcome [on|off|toggle]` (sin args
  toggle) persistido → PASS 2026-12-26 (`sh /tmp/opencode/p73_test.sh`,
  exit 0, `RESULT=PASS`): dashboard con `my-nvim`, secciones Empezar/Buscar/
  Editar LSP/MyNvim, footer `:MyNvim welcome off`, 56 highlights, buffer no
  modificable; `welcome` sin args togglea y persiste, `off`/`on` explícitos,
  argumento inválido rechazado; con `off` la nueva sesión no muestra
  bienvenida y `status` dice `welcome: off`; con `on` vuelve a mostrarla.
- [x] A7.4 `:MyNvim uninstall [--yes]` con confirmación escribiendo
  `uninstall`; manifiesto de propiedad que escribe `install.sh`
  (`stdpath('state')/my-nvim/installed.list`) con lo que creó/instaló
  (config, data, plugins/parsers, binarios y paquetes npm nuevos, state/cache
  nuevos); uninstall borra solo esas rutas, valida entradas peligrosas y
  nunca toca herramientas/historial/caché preexistentes ni paquetes del
  sistema → PASS 2026-12-26 (`sh /tmp/opencode/p74_test.sh`, exit 0,
  `RESULT=PASS`): sin manifiesto no borra nada; cancelar no borra; confirmar
  `uninstall` borra solo lo listado y preserva `uv-user`, historial y caché
  ajenos; `--yes` no pregunta; entradas `/`, `..`, relativas y home/state se
  ignoran; uninstall real sale de nvim y limpia `state/nvim` recreado;
  `install.sh` pasa `sh -n` y registra config/npm/state/cache; correr
  `sh install.sh` desde el propio config local también registra config/data
  (PASS caso 8: `Config local:` + manifiesto con config y data).
- [x] A8.1 `core/packages.lua`: detecta faltantes (Node.js/npm con versión y
  mínimo requerido, paquetes NPM, Python, herramientas y sistema) y abre modal
  flotante al `VimEnter` con UI; `q`/`Esc` cierra; headless no abre → PASS
  2026-12-26 (`sh /tmp/opencode/p81_test.sh`, exit 0, `RESULT=PASS`): PATH
  vacío detecta Node/npm/paquetes; node v18.19.0/npm v9.8.1 reportan versión
  y mínimo; con todo presente 0 issues; modal muestra intro, Node/npm, URL,
  `:MyNvim install` y `q: cerrar`, y `q` cierra; `check_and_show` headless
  devuelve false; `init.lua` carga `core.packages`.
- [x] A8.2 `:MyNvim install`: instala faltantes solo con gestores existentes
  (`node`+`npm` → paquetes NPM fijados en `~/.npm-global`; `uv` → pyright/ruff;
  fallback `pip --user`), registra únicamente rutas nuevas en el manifiesto y
  avisa pendientes cuando falta Node/npm/uv/pip o herramientas de sistema →
  PASS 2026-12-26 (`sh /tmp/opencode/p82_test.sh`, exit 0, `RESULT=PASS`):
  sin gestores no instala y muestra links; con npm+uv instala faltantes y
  registra prefijo/tool/bins; con `~/.npm-global` y `ruff` preexistentes solo
  registra lo nuevo; sin uv usa pip y registra bins/site-packages nuevos; con
  todo presente no ejecuta gestores; subcomando/completion `install` OK.
  Regresión A8.1 PASS (`sh /tmp/opencode/p81_test.sh`).
- [x] A8.3 `core/env.lua`: agrega `~/.local/bin` y `~/.npm-global/bin` al
  `PATH` de nvim al arrancar (antes de `core`, LSP y `packages`), sin duplicar,
  para que el modal de faltantes y los LSP funcionen aunque el shell/tmux/SSH
  traiga un `PATH` viejo; `install.sh` avisa que la config lo hace sola →
  PASS 2026-12-26 (`sh /tmp/opencode/p83_test.sh`, exit 0, `RESULT=PASS`):
  `PATH` mínimo queda `~/.local/bin:~/.npm-global/bin:...`; requerir dos veces
  o con dirs ya presentes no duplica; con un solo dir agrega solo el faltante;
  con binarios solo en dirs de usuario y `PATH` mínimo `issues()=0`;
  `init.lua` requiere `core.env` antes que `core`. Regresiones A8.1/A8.2 PASS.
- [x] A8.4 atajos de completion de `blink.cmp` en `lua/plugins/init.lua`:
  `<Space>`/`<C-y>` aceptan, `<Tab>`/`<S-Tab>` navegan (y siguen saltando
  snippets), `<Up>`/`<Down>` navegan, `<Esc>`/`<C-e>` cierran el menú; sin
  menú todo cae a su comportamiento nativo (espacio inserta, Esc a normal) →
  PASS 2026-12-29 (`sh /tmp/opencode/p84_test.sh`, exit 0, `RESULT=PASS`):
  mapeos insert de blink para Space, Tab, S-Tab, Esc, C-Y, C-E, Down y Up con
  las acciones esperadas; en buffer sin menú, espacio inserta normalmente.
- [x] A8.5 cambiar aceptar de `<Space>` a `<Enter>` en `blink.cmp`:
  `<CR>` acepta con menú abierto y sin menú hace salto de línea nativo; el
  espacio vuelve a insertar espacio siempre → PASS 2026-12-29
  (`sh /tmp/opencode/p85_test.sh`, exit 0, `RESULT=PASS`): mapeo insert de
  `<CR>` es `Select And Accept`, `<Space>` no tiene mapeo de aceptar, y sin
  menú `<CR>` inserta salto de línea.
- [x] A9.1 `core/explorer.lua`: explorador sobre netrw en `filetype=netrw`:
  `hjkl`/`-` navegan, `Enter`/`E` abren archivo (deja `,e` abierto), `p`
  preview toggle, `q` cierra preview y luego explorador, `s`/`v` splits,
  `H` oculta/muestra dotfiles (arranca ocultando), `Y` copia ruta absoluta,
  `S` selecciona, `C` clona (o copia si hay `X` pendiente), `X` corta,
  `V` mueve, `D` borra con `y/N` (recursivo solo en cwd; protege `.git` y
  cwd), `R` renombra, `M` mkdir, `T` crea archivo, `<Esc>` cancela `X`,
  `<C-l>` refresca; colisiones en lote con `[S]olo faltantes /
  [O]verescribir / [C]ancelar` → PASS 2026-12-30
  (`sh /tmp/opencode/p91_test.sh`, exit 0, `RESULT=PASS`): ocultos,
  navegación, preview (y binario ignorado), `q` 2 niveles, splits, ruta,
  selección/clon archivo y carpeta, `T`/`M`/`R` con reintento, `X+V`,
  `X+Esc`, `X+C`, conflictos S/O/C, `D` con confirmación/recursivo/protección
  `.git`/fuera de cwd y `<C-l>`.
- [x] A9.2 preview del explorador ocupa el área de la ventana principal
  (reemplaza su buffer con `previewwindow`), conserva el ancho del explorador
  (`25Lexplore`) y restaura main al cerrar con `p`/`q`/`Enter`/`E`/`s`/`v` →
  PASS 2026-12-30 (`sh /tmp/opencode/p91_test.sh`, exit 0, `RESULT=PASS`):
  preview ≥70% del ancho, explorador sin cambiar ancho, `Enter` con preview
  activo cierra preview y abre archivo en main sin cerrar el explorador.
- [x] A9.3 `nvim <carpeta>` abre igual que `,e` (explorador 25% + main vacío);
  preview dinámico al mover cursor `j/k`/`CursorMoved` (binario/>1MB conserva
  el anterior), `p` on/off y foco siempre en el explorador; sin main, split
  explorador 25% + preview 75% → PASS 2026-12-30 (`sh /tmp/opencode/p92_test.sh`,
  exit 0, `RESULT=PASS`): layout `nvim <folder>`, anchos 25/75, preview ≥70%,
  `j/k` dinámico sin robar foco, binario ignorado, `CursorMoved`, toggle y
  restauración de main; regresión A9.1/A9.2 (`sh /tmp/opencode/p91_test.sh`,
  exit 0, `RESULT=PASS`).
- [x] A10.1 welcome alineado en bloque: filas de items a un mismo margen,
  claves/descripciones/títulos por columna, header y footer centrados sobre
  el bloque, dos columnas si entran y fallback a una; alto real de ventana
  (descuenta statusline) para centrar vertical → PASS 2026-12-30
  (`sh /tmp/opencode/p93_test.sh`, exit 0, `RESULT=PASS`): 140x40 en dos
  columnas y 80x48 en una columna, alineaciones y centrado vertical.
- [x] A10.2 tabs de buffers estilo VSCode (`core/tabline.lua` + `showtabline=2`):
  un tab por buffer listado con nombre/`[+]`, activo resaltado, contador
  `N buffers`, click activa y `×` cierra; `core/buffer.lua` cierra solo el
  buffer objetivo conservando ventanas y otros buffers (modificado avisa;
  `,bX`/force cierra; último buffer deja main vacío) → PASS 2026-12-30
  (`sh /tmp/opencode/p94_test.sh`, exit 0, `RESULT=PASS`): tabline/contador,
  click, `,bx` solo actual, modificado/forzado, `×` no actual, último buffer
  y buffer en dos splits; regresiones p91/p92/p93 PASS.

### Fuera de esta vuelta (decidido)
- **IA: gate explícito.** Recién cuando P0–P4 estén funcionando y verificados
  se abre la fase IA (OC-3 diferida a M6.2; el split con `opencode` queda como
  fase posterior a eso). Nada de IA antes.
- Debug/DAP (M5 del plano), runner de tests, ghost-text IA.
- Promover el sandbox a `~/.config/nvim`: P5 (aprobado 2026-12-25).

## Decisiones cerradas

- Base limpia en `_sandbox_/`; de `_keys/` solo ideas de `PLUGINS.md`, sin su manager.
- Gestor: `vim.pack` nativo. Requiere nvim ≥0.12; P5 soporta Ubuntu 26.04
  x86_64, Alpine 3.23 i686 y Termux arm64.
- Alcance candidato: núcleo **M0–M4** del plano (arranque, estética/ayuda,
  navegación, edición, LSP/lint/formato).
- Tema: solo flatline (OC-1 cerrada). IA: chat diferido (OC-3 diferida).

## Pendientes con opciones (se resuelven al descomponer cada pieza)

- **OC-2 — Motor de completion (RESUELTA 2026-12-24: [a] blink.cmp v1.10.2)**.
  Contexto verificado:
  - El backup usaba nvim-cmp, pero `_keys/lua/plugins/cmp-lsp.lua:3-6` documenta
    que nvim-cmp v2 ya no trae fuentes built-in (la fuente LSP hay que ponerla
    aparte) y que eso obligó a escribir una fuente propia de 199 líneas.
    Nativa experimental existía pero inestable. O sea: el esquema viejo, tal cual,
    no se reutiliza gratis.
  - `blink.cmp` (propuesto en el plano): motor de completion actual con fuentes
    LSP/buffer/snippets/cmdline incluidas (sin plugin por fuente) y fuzzy matcher
    propio; su repo advierte que la v2 está en desarrollo con breaking changes —
    si se elige, se fija la línea **v1 estable** al construir el átomo.
  - Nativo de nvim 0.13 (`vim.lsp.completion`): cero plugins, pero menú y
    experiencia más pobres que un motor dedicado.
  - Costo: blink = 1 plugin; nvim-cmp = motor + fuentes sueltas; nativo = 0.
- **Instalaciones de servidores** (P4): qué binario, por qué gestor (pip/npm/
  binario local) y su verificación — se lista al abrir cada lenguaje.
- **OC-3 — Chat IA**: diferida. Al abrirla: opencode.nvim vs CodeCompanion y
  proveedor cloud/local (configurado en opencode, nunca keys en el repo).

## Presupuesto (rangos del plano, según alcance M0–M4)

| Pieza | Rango PLAN.md |
|---|---|
| P0/M0 Esqueleto | 15–30 min |
| P1/M1 Estética y ayuda | 30–60 min |
| P2/M2 Navegación e interfaz | 1–2 h |
| P3/M3 Edición (parsers + completion) | 1–2 h |
| P4/M4 LSP/lint/formato | 2–4 h |
| **Núcleo M0–M4** | **≈5–9,5 h** (suma de rangos; instalaciones de P4 sin presupuestar hasta descomponer) |

Riesgos: red para descargas; ruedas de pyright en Python 3.14; nombre exacto de
binarios de `vscode-langservers-extracted` al instalarlos; breaking changes de
blink v2 si no se fija v1.

## Mapa de atajos v1 (aprobado 2026-12-22 — definición, aún sin código)

Principios: una acción = un solo hogar; familia por contexto (`b` buffer,
`w` tab, `t` terminal, `l` LSP, `f` buscar, `g` git, `d` debug, `a` IA).
Vocabulario CRUD en las familias de objetos: `c` crear, `x` cerrar, `X`
forzar, `n` siguiente, `b` previo, `l` listar (`z` zoom es global de ventana:
`,z`). Las
familias de dominio (`f`, `l`, `g`) no fuerzan CRUD: el sufijo nombra la cosa
(`lx` diagnósticos, `gb` blame). Sin doble-leader; todo mapa lleva `desc` (la
ayuda `:KeymapHelp` se genera desde ahí, sin lista fija que se desactualice).
Comandos propios: PascalCase en inglés (`:KeymapHelp`). Números: absoluto + relativo.
Leader = **coma** (aplicado en la corrección de A0.1, 2026-12-22).
Los singletons `,x` / `,z` operan sobre la ventana actual: es el contexto
implícito; `,bx` / `,wx` / `,tx` cierran el objeto de cada familia.

| Tecla | Acción |
|---|---|
| `<C-s>` (n/i) | Guardar (`:w`) |
| `<C-q>` | Salir de nvim (`:qa`) |
| `<C-h/j/k/l>` | Moverse entre ventanas de nvim |
| `,s` / `,S` | Split horizontal / vertical (como tmux) |
| `,x` | Cerrar ventana/pane (`:q`) |
| `,z` | Zoom toggle de la ventana (maximiza y restaura) |
| `,e` | Explorador on/off |
| `,h` | `:KeymapHelp` |
| `,j` / `,k` | Mover línea/bloque (normal/visual) |
| `,m` | Preview Markdown (solo buffers `.md`) |
| `<F5>` | Recargar config (recarga real de módulos Lua: pendiente) |
| `,bc` / `,bx` / `,bX` | Buffer: crear / cerrar / forzar cierre |
| `,bn` / `,bb` / `,bl` | Buffer: siguiente / anterior / listar |
| `,wc` / `,wx` | Tab: crear / cerrar |
| `,wn` / `,wb` / `,wl` | Tab: siguiente / anterior / listar |
| `,tc` / `,tx` | Terminal: abrir / cerrar |
| `,tp` / `,tj` / `,tw` | Terminal: correr Python / Node / servidor web `localhost:8080` |
| `,tn` / `,tb` | Reservados: terminal siguiente / anterior |
| `,ld/lD/li/lt` | LSP: definición / declaración / implementación / tipo |
| `,lR/lr/la/lf/lx` | LSP: referencias / rename / code-action / formatear / diagnósticos |
| `,ff/fg/fb/fh/fr/fl` | Buscar: archivos / texto / buffers / ayuda / recientes / símbolos |
| `,g…` | Git: reservado, se define en pieza aparte (sin gitsigns) sin forzar CRUD |
| `,d…` / `,a…` | Reservados: debug (M5) / IA (gate posterior al núcleo) |
| `K`, `[d`/`]d` | Hover / saltar diagnóstico (nativos se conservan) |

Resize de ventanas nvim: `<C-w>` nativo (`Alt+H/J/K/L` es de tmux).
Los mapas de piezas que aún no existen están escritos y comentados en
`lua/core/keymap.lua` (`f`, `l`, `g`, `m`, `<F5>`).

Trucos (veredicto): `jk` salir de insert SÍ (timeout corto); `kj` y `;;` NO;
mover línea/bloque SÍ pero NO con Alt+jk (ver conflicto tmux abajo);
`j/k` visuales centrados SÍ; `<C-d>` vuelve a scroll nativo centrado;
`<Esc>` limpiar búsqueda SÍ. Contextuales: completion `Tab/S-Tab` navegar,
`Enter` confirma solo con selección explícita; telescope `<C-j/k>`, `<C-q>` a quickfix.

### Convivencia con tmux (`~/.config/tmux/tmux.conf`, leída 2026-12-22)

- tmux: prefijo `Alt+a`; capa directa `Alt+…` (sin prefijo): `Alt+h/j/k/l`
  panes, `Alt+H/J/K/L` resize, `Alt+s/S` splits de tmux, `Alt+x` cerrar pane,
  `Alt+b/n` ventana anterior/siguiente, `Alt+c` ventana nueva, `Alt+N/B` swap,
  `Alt+z` zoom. Esas teclas llegan a tmux **antes** que a nvim: nvim no se mapea ahí.
- Regla: en nvim, Alt+letra queda libre para tmux; leader-coma y Ctrl-espacial son de nvim.
- Conflicto detectado: el mover-líneas con `Alt+j/k` del backup pisa `Alt+j/k`
  de tmux (cambiar de pane). Decidido 2026-12-22: mover línea/bloque (normal
  y visual) con `,j` / `,k` (leader-coma; libres en el mapa v1 y sin conflicto
  con tmux, que usa la capa Alt). Descartadas: `<A-j/k>` (tmux), `J/K` pelados
  (unir líneas / hover), `<C-j/k>` (Ctrl-J ≈ Enter en terminal).
- Workspaces entre procesos: tmux (`Alt+b/n` ventana anterior/siguiente,
  `Alt+c` nueva). Dentro de nvim mandan los buffers (`,b…`); las tabs propias
  viven en `,w…` y son secundarias (layouts que comparten buffers).
- Navegación entre ventanas de nvim (decidido 2026-12-22): `<C-h/j/k/l>`
  mueve **solo dentro de nvim**; no cruza a tmux. Para cambiar de pane se
  usan los `Alt+h/j/k/l` de tmux, intactos. Cero binds de tmux modificados.

## Cómo sigue

Descomponer pieza por pieza (P0 → P1 → …): al abrir cada una se escriben sus
átomos con check + comando + PASS y recién ahí se piden las aprobaciones que
faltan (OC-2 en P3, instalaciones en P4). Sin PASS no hay átomo siguiente.
La construcción está **en pausa** hasta que el usuario la retome.
