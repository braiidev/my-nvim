# my-nvim

Configuración portable de Neovim (IDE) para Ubuntu Server 26.04 x86_64,
Alpine 3.23 i686 y Termux aarch64. Usa Neovim ≥ 0.12, `vim.pack` nativo y
LSP nativo (`vim.lsp.config` / `vim.lsp.enable`), sin gestor de plugins
externo.

## Instalación

Desde cualquier máquina con `curl` y `sh`:

```sh
curl -fsSL https://raw.githubusercontent.com/braiidev/my-nvim/main/install.sh | sh
```

Desde un checkout local del repo:

```sh
sh install.sh
```

El destino por defecto es `~/.config/nvim`; se respeta
`${XDG_CONFIG_HOME:-$HOME/.config}/${NVIM_APPNAME:-nvim}`. Variables útiles:

- `BDEV_REPO_URL`: repo a clonar (default
  `https://github.com/braiidev/my-nvim.git`; acepta `file://` para pruebas).
- `BDEV_BRANCH`: rama (default `main`).

## Qué hace `install.sh`

1. Detecta plataforma/arquitectura y resuelve el directorio de config.
2. Revisa paquetes del sistema y, si faltan, muestra la lista y pregunta por
   `/dev/tty` antes de instalar: `sudo apt-get` en Ubuntu, `doas`/`sudo apk`
   en Alpine, `pkg` sin privilegios en Termux. Si decís que no o no hay TTY,
   imprime los comandos exactos y sale con código 1.
3. Clona el repo en el destino; si ya es un clone de `my-nvim`, actualiza con
   `git fetch` + `git merge --ff-only`. Si hay una configuración vieja o ajena,
   pide qué hacer (ver «Convivencia con una configuración existente»).
4. Instala Neovim ≥ 0.12 si falta o es viejo, y las dependencias de usuario
   con versiones fijadas (ver «Dependencias externas» en `TODO.md`).
5. Ejecuta `nvim --headless` una vez para que `vim.pack` baje los plugins
   fijados en `nvim-pack-lock.json` y `nvim-treesitter` instale los parsers.
6. Corre un smoke final (bienvenida, plugins, mapas y parsers). No modifica
   `.bashrc`: si faltan directorios en `PATH`, imprime el `export PATH=...`.
   Además, la config agrega `~/.local/bin` y `~/.npm-global/bin` al `PATH` de
   nvim al arrancar (`core/env.lua`), así funciona aunque tmux/SSH traiga un
   entorno viejo.

## Convivencia con una configuración existente

Si `${XDG_CONFIG_HOME:-$HOME/.config}/${NVIM_APPNAME:-nvim}` ya existe y no es
un clone de `braiidev/my-nvim` (por ejemplo un clone viejo de `mynvim`, una
config personal o un symlink), o si
`${XDG_DATA_HOME:-$HOME/.local/share}/${NVIM_APPNAME:-nvim}` tiene restos que
Neovim auto-carga (`site/pack/*/start`, `site/parser`, `site/queries`),
`install.sh` muestra qué encontró (origen, commit, cambios locales, tamaño,
plugins/parsers legacy) y pregunta por `/dev/tty`:

- `B` (Enter): conserva backup; renombra a `<ruta>.bak-YYYYmmdd-HHMMSS`
  (con `-2`, `-3`… si ya existe) y continúa. Es reversible y es el default si
  no hay TTY.
- `E`: elimina la config/datos existentes. **No es reversible**; sólo con
  confirmación explícita `E`/`eliminar`.
- `C`: cancela sin tocar nada y sale con código 1.

En clones propios de `my-nvim` nunca se toca `~/.local/share/nvim`. Los
directorios `state/` y `cache/` no se mueven (historial, shada, logs). Un
symlink se mueve como symlink; su destino no se modifica.

Para restaurar la configuración vieja (con `my-nvim` instalado):

```sh
rm -rf ~/.config/nvim ~/.local/share/nvim
mv ~/.config/nvim.bak-<fecha> ~/.config/nvim
mv ~/.local/share/nvim.bak-<fecha> ~/.local/share/nvim
```

## Actualización

Al iniciar Neovim (solo con UI, nunca headless), `core/update.lua` hace
`git fetch origin main` en segundo plano con un throttle de 24 h (estado en
`stdpath('state')/my-nvim-update`). Si hay commits nuevos en `origin/main`,
muestra:

- un aviso `Nueva actualización disponible (N commits). Para actualizar:
  :MyNvim update`;
- un indicador ` ↑N` en la statusline.

`:MyNvim update` (alias `:MyNvimUpdate`) verifica que no haya cambios locales en la config, ejecuta
`git pull --ff-only origin main` y reinicia Neovim con `:restart` (sesión,
buffers y ventanas se conservan). Si hay cambios locales o el pull no es
fast-forward, avisa y no toca nada. También se puede seguir actualizando con
`curl .../install.sh | sh`, que hace el mismo pull y re-bootstrap.

Si la actualización cambia `nvim-pack-lock.json`, antes de reiniciar se
sincronizan los plugins contra el lockfile con un `nvim --headless` que ejecuta
`vim.pack.update(nil, { force = true, target = 'lockfile' })` (instala plugins
nuevos y mueve los existentes a la revisión fijada). Si esa sincronización
falla, avisa el error y sugiere `:packupdate ++lockfile` + `:restart`.

## `:MyNvim`

Comando único para gestionar la config:

- `:MyNvim` / `:MyNvim status`: HEAD, actualización disponible, plugins,
  parsers y estado de la bienvenida.
- `:MyNvim config`: panel flotante de ajustes (tema, números, búsqueda,
  edición, ventanas, bienvenida, chequeo de updates). `j/k` mover,
  `Espacio/Enter` alternar, `h/l` cambiar, `r` resetear, `q` cerrar. Se
  guarda en `stdpath('state')/my-nvim/settings.json`. `:MyNvim config dir`
  abre la carpeta de config.
- `:MyNvim restart`: `:restart` real (conserva buffers/ventanas); también
  `<F5>`.
- `:MyNvim update`: actualiza config/plugins y reinicia.
- `:MyNvim install`: instala solo lo que falta usando gestores ya presentes
  (`node`+`npm` → LSPs npm en `~/.npm-global`; `uv` → `pyright`/`ruff`; si no
  hay `uv`, `pip --user`). No instala Node/npm ni usa sudo; si falta Node o
  npm muestra cómo instalarlo. Lo nuevo se registra en el manifiesto.
- Al iniciar, si faltan dependencias (Node.js/npm con versión mínima, paquetes
  NPM, Python, herramientas o sistema), se abre un modal flotante
  `my-nvim · dependencias faltantes` con detalle y cómo resolverlo; `q`/`Esc`
  cierra. En headless no se muestra.
- `:MyNvim health`: chequeos de nvim, binarios, LSPs, plugins y parsers.
- `:MyNvim welcome [on|off|toggle]`: muestra/oculta la bienvenida (sin
  argumento alterna).
- `:MyNvim uninstall [--yes]`: borra **solo** lo que `install.sh` creó o
  instaló, según el manifiesto `stdpath('state')/my-nvim/installed.list`
  (config, data, plugins/parsers, binarios y paquetes npm nuevos, state/cache
  si no existían antes). No toca herramientas, historial ni caché que ya
  tenías (por ejemplo un `uv` propio) ni paquetes del sistema (apt/apk/pkg).
  Sin manifiesto no borra nada. Sin `--yes` muestra la lista y pide escribir
  `uninstall`. Las instalaciones anteriores a este manifiesto deben correr
  `install.sh` una vez para registrarse; lo que ya existía se conserva.

## Uso rápido

```sh
nvim                # abre bienvenida
nvim archivo.py     # editar
nvim carpeta/       # abrir proyecto
```

Atajos principales: `,ff` archivos, `,fg` buscar texto, `,e` explorador,
`,h` ayuda de atajos, `,ld` definición, `,lx` diagnósticos, `,m` preview
Markdown. El mapa completo está en `TODO.md` y en `:KeymapHelp`.

Explorador (`,e`, y `nvim <carpeta>` abre el mismo layout 25% + main):
`j/k` lista, `h/l` subir/entrar, `-` subir, `Enter`/`E` editar (sin cerrar el
explorador), `p` preview toggle (reemplaza la ventana principal conservando
el ancho del explorador; con preview activo `j/k` actualiza el archivo bajo el
cursor), `q` cerrar preview y luego explorador, `s/v` splits, `H` ocultos,
`Y` copiar ruta absoluta,
`S` seleccionar, `X` cortar, `V` mover pegado, `C` clonar/copiar pegado,
`D` borrar con confirmación, `R` renombrar, `M` nueva carpeta, `T` nuevo
archivo, `Esc` cancelar corte, `<C-l>` refrescar. El borrado recursivo solo
se permite dentro del `cwd`; `.git` y el `cwd` están protegidos.

Tabs de buffers (barra superior): cada buffer listado aparece con su nombre y
`[+]` si está modificado, el activo resaltado y el contador de buffers a la
derecha. Click izquierdo activa el tab; click en `×` cierra solo ese buffer.
`,bn` siguiente buffer, `,bb` anterior, `,bx` cierra el actual (avisa si hay
cambios sin guardar), `,bX` fuerza el cierre solo de ese buffer y `,bl` lista
los buffers.

## Verificación manual

```sh
nvim --version                     # >= 0.12
nvim --headless -c 'quit'          # arranca sin errores
nvim --headless -c 'PluginList' -c 'qa!'  # plugins de vim.pack
```

Dependencias, versiones fijadas y matriz por plataforma: `TODO.md`
(sección «Dependencias externas»). El detalle de piezas y presupuesto está
en el mismo archivo.
