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
   `git fetch` + `git merge --ff-only`; si el directorio es ajeno y no está
   vacío, aborta sin tocarlo.
4. Instala Neovim ≥ 0.12 si falta o es viejo, y las dependencias de usuario
   con versiones fijadas (ver «Dependencias externas» en `TODO.md`).
5. Ejecuta `nvim --headless` una vez para que `vim.pack` baje los plugins
   fijados en `nvim-pack-lock.json` y `nvim-treesitter` instale los parsers.
6. Corre un smoke final (bienvenida, plugins, mapas y parsers). No modifica
   `.bashrc`: si faltan directorios en `PATH`, imprime el `export PATH=...`.

## Uso rápido

```sh
nvim                # abre bienvenida
nvim archivo.py     # editar
nvim carpeta/       # abrir proyecto
```

Atajos principales: `,ff` archivos, `,fg` buscar texto, `,e` explorador,
`,h` ayuda de atajos, `,ld` definición, `,lx` diagnósticos, `,m` preview
Markdown. El mapa completo está en `TODO.md` y en `:KeymapHelp`.

## Verificación manual

```sh
nvim --version                     # >= 0.12
nvim --headless -c 'quit'          # arranca sin errores
nvim --headless -c 'PluginList' -c 'qa!'  # plugins de vim.pack
```

Dependencias, versiones fijadas y matriz por plataforma: `TODO.md`
(sección «Dependencias externas»). El detalle de piezas y presupuesto está
en el mismo archivo.
