#!/bin/sh
# install.sh — instalador portable de my-nvim (P5).
# POSIX sh: corre en Ubuntu x86_64, Alpine i686 y Termux aarch64.

set -u

REPO_URL="${BDEV_REPO_URL:-https://github.com/braiidev/my-nvim.git}"
BRANCH="${BDEV_BRANCH:-main}"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/${NVIM_APPNAME:-nvim}"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/${NVIM_APPNAME:-nvim}"
LOCAL_BIN="$HOME/.local/bin"
NPM_BIN="$HOME/.npm-global/bin"
STATE_BASE="${XDG_STATE_HOME:-$HOME/.local/state}"
CACHE_BASE="${XDG_CACHE_HOME:-$HOME/.cache}"
NVIM_STATE="$STATE_BASE/${NVIM_APPNAME:-nvim}"
NVIM_CACHE="$CACHE_BASE/${NVIM_APPNAME:-nvim}"
MANIFEST="$STATE_BASE/my-nvim/installed.list"
ORIG_PATH="${PATH:-}"

NVIM_VERSION=0.13.0
NVIM_URL="https://github.com/neovim/neovim/releases/download/v${NVIM_VERSION}/nvim-linux-x86_64.tar.gz"
NVIM_TAR_SHA=c5729f72f4e1928b5a986237f6b9e0751471724734389c3d6110dab857a805a0

TREE_SITTER_VERSION=0.27.3
TREE_SITTER_URL="https://github.com/tree-sitter/tree-sitter/releases/download/v${TREE_SITTER_VERSION}/tree-sitter-linux-x64.gz"
TREE_SITTER_GZ_SHA=7e2749220beb2aa6cfdde777b71539bd6dfbbcaf6ad5ecf5c2fe19eeeabb2c6e

UV_VERSION=0.11.16
UV_URL="https://github.com/astral-sh/uv/releases/download/${UV_VERSION}/uv-x86_64-unknown-linux-gnu.tar.gz"
UV_TAR_SHA=74947fe2c03315cf07e82ab3acc703eddef01aba4d5232a98e4c6825ec116131

TAPLO_VERSION=0.10.0
TAPLO_URL="https://github.com/tamasfe/taplo/releases/download/${TAPLO_VERSION}/taplo-linux-x86_64.gz"
TAPLO_GZ_SHA=8fe196b894ccf9072f98d4e1013a180306e17d244830b03986ee5e8eabeb6156

LUAL_VERSION=3.19.4
LUAL_URL="https://github.com/LuaLS/lua-language-server/releases/download/${LUAL_VERSION}/lua-language-server-${LUAL_VERSION}-linux-x64.tar.gz"
LUAL_TAR_SHA=a43117ea088ff99c5b312e57c2d491d5fe4d31c9014550778d95aee1e356a558

PYRIGHT_VERSION=1.1.414
RUFF_VERSION=0.17.8

NVIM_ALPINE_VERSION=0.12.2-r1
NVIM_ALPINE_URL="https://dl-cdn.alpinelinux.org/alpine/edge/community/x86/neovim-${NVIM_ALPINE_VERSION}.apk"
NVIM_ALPINE_SHA=5a253a3d20bc064928f79d55c25302af448ffbc9489ce6cb359b6abfa76e638a
TREE_SITTER_ALPINE_URL="https://dl-cdn.alpinelinux.org/alpine/edge/community/x86/tree-sitter-0.27.1-r0.apk"
TREE_SITTER_ALPINE_SHA=77eeac9e055de28dbdd5b8ab33d37a4451e2e63368ee3ee27e4f52000a1d7ce6

TMP_CURRENT=""
SMOKE_FILE=""
cleanup_tmp() {
  if [ -n "$TMP_CURRENT" ]; then
    rm -f "$TMP_CURRENT"
    TMP_CURRENT=""
  fi
  if [ -n "$SMOKE_FILE" ]; then
    rm -f "$SMOKE_FILE"
    SMOKE_FILE=""
  fi
}
trap cleanup_tmp EXIT HUP INT TERM

fetch_tmp() {
  cleanup_tmp
  TMP_CURRENT=$(mktemp "${TMPDIR:-/tmp}/my-nvim.XXXXXX") || {
    printf 'Error: mktemp falló.\n' >&2
    exit 1
  }
  curl -fsSL --retry 2 -o "$TMP_CURRENT" "$1" || {
    printf 'Error: descarga falló: %s\n' "$1" >&2
    exit 1
  }
}

verify_tmp_sha() {
  printf '%s  %s\n' "$1" "$TMP_CURRENT" | sha256sum -c - >/dev/null 2>&1 || {
    printf 'Error: sha256 no coincide para %s.\n' "$2" >&2
    exit 1
  }
}

refresh_cmd_cache() {
  hash -r 2>/dev/null || true
}

# Manifiesto de propiedad: solo se registran rutas que install.sh crea/instala.
# `:MyNvim uninstall` borra únicamente estas rutas; nunca toca herramientas,
# historial o caché preexistentes del usuario.
manifest_add() {
  [ -n "${1:-}" ] || return 0
  mkdir -p "${MANIFEST%/*}" 2>/dev/null || return 0
  if [ -f "$MANIFEST" ] && grep -Fxq -- "$1" "$MANIFEST" 2>/dev/null; then
    return 0
  fi
  printf '%s\n' "$1" >> "$MANIFEST" || true
}

NPM_PKGS_ALL="typescript typescript-language-server vscode-langservers-extracted bash-language-server yaml-language-server @olrtg/emmet-language-server pyright"
NPM_BINS_ALL="tsc tsserver typescript-language-server vscode-html-language-server vscode-css-language-server vscode-json-language-server emmet-language-server bash-language-server yaml-language-server pyright pyright-langserver"

npm_snapshot() {
  PRE_NPM_DIR=0
  [ -e "$HOME/.npm-global" ] && PRE_NPM_DIR=1
  PRE_NPM_PKGS=""
  for p in $NPM_PKGS_ALL; do
    [ -e "$HOME/.npm-global/lib/node_modules/$p" ] && PRE_NPM_PKGS="$PRE_NPM_PKGS $p"
  done
  PRE_NPM_BINS=""
  for b in $NPM_BINS_ALL; do
    { [ -e "$NPM_BIN/$b" ] || [ -L "$NPM_BIN/$b" ]; } && PRE_NPM_BINS="$PRE_NPM_BINS $b"
  done
}

npm_record_after() {
  if [ "$PRE_NPM_DIR" -eq 0 ]; then
    manifest_add "$HOME/.npm-global"
    return 0
  fi
  for p in $NPM_PKGS_ALL; do
    case " $PRE_NPM_PKGS " in
      *" $p "*) ;;
      *) manifest_add "$HOME/.npm-global/lib/node_modules/$p" ;;
    esac
  done
  for b in $NPM_BINS_ALL; do
    case " $PRE_NPM_BINS " in
      *" $b "*) ;;
      *) manifest_add "$NPM_BIN/$b" ;;
    esac
  done
}

usage() {
  cat <<'EOF'
Uso:
  sh install.sh
  curl -fsSL https://raw.githubusercontent.com/braiidev/my-nvim/main/install.sh | sh

Instala my-nvim en ${XDG_CONFIG_HOME:-$HOME/.config}/${NVIM_APPNAME:-nvim}.
Plataformas soportadas: Ubuntu x86_64, Alpine i686, Termux aarch64.

Variables:
  XDG_CONFIG_HOME  base de config (default ~/.config)
  NVIM_APPNAME     nombre del directorio de config (default nvim)
  BDEV_REPO_URL    repo a clonar/actualizar (default github.com/braiidev/my-nvim)
  BDEV_BRANCH      rama a usar (default main)

Si faltan paquetes del sistema, pregunta por /dev/tty antes de instalar
(sudo en Ubuntu, doas/sudo en Alpine, pkg sin privilegios en Termux).
Si no hay TTY o decís que no, imprime los comandos exactos y sale 1.
EOF
}

have() {
  command -v "$1" >/dev/null 2>&1
}

add_pkg() {
  case " $MISSING_PKGS " in
    *" $1 "*) ;;
    *) MISSING_PKGS="${MISSING_PKGS:+$MISSING_PKGS }$1" ;;
  esac
}

alpine_need_lib() {
  if [ ! -e "/usr/lib/$1" ] && [ ! -e "/lib/$1" ]; then
    add_pkg "$2"
  fi
}

detect_platform() {
  ARCH=$(uname -m 2>/dev/null || printf 'desconocida')
  PLATFORM=desconocida
  if [ -n "${TERMUX_VERSION:-}" ] || [ "${PREFIX:-}" = "/data/data/com.termux/files/usr" ]; then
    PLATFORM=termux
  elif [ -f /etc/alpine-release ]; then
    PLATFORM=alpine
  elif [ -r /etc/os-release ]; then
    OS_ID=$(. /etc/os-release 2>/dev/null; printf '%s' "${ID:-}")
    if [ "$OS_ID" = ubuntu ]; then
      PLATFORM=ubuntu
    fi
  fi
  case "$PLATFORM:$ARCH" in
    ubuntu:x86_64|alpine:i686|termux:aarch64) ;;
    *)
      printf 'Plataforma no soportada: %s/%s (soportadas: Ubuntu x86_64, Alpine i686, Termux aarch64).\n' \
        "$PLATFORM" "$ARCH" >&2
      exit 1
      ;;
  esac
}

collect_missing() {
  MISSING_PKGS=""
  have git || add_pkg git
  have curl || add_pkg curl
  have tar || add_pkg tar
  have gzip || add_pkg gzip
  if [ "$PLATFORM" = ubuntu ]; then
    if ! have cc || ! have make; then add_pkg build-essential; fi
    have fzf || add_pkg fzf
    have rg || add_pkg ripgrep
    have node || add_pkg nodejs
    have npm || add_pkg npm
  elif [ "$PLATFORM" = alpine ]; then
    if ! have cc || ! have make; then add_pkg build-base; fi
    have fzf || add_pkg fzf
    have rg || add_pkg ripgrep
    have node || add_pkg nodejs
    have npm || add_pkg npm
    have tree-sitter || add_pkg tree-sitter-cli
    have taplo || add_pkg taplo
    have lua-language-server || add_pkg lua-language-server
    have ruff || add_pkg ruff
    # Libs que necesita el APK edge de Neovim 0.12 (el de v3.23 trae 0.11).
    alpine_need_lib libintl.so.8 libintl
    alpine_need_lib libluajit-5.1.so.2 luajit
    alpine_need_lib libluv.so.1 libluv
    alpine_need_lib libunibilium.so.4 unibilium
    alpine_need_lib libutf8proc.so.3 utf8proc
    alpine_need_lib libuv.so.1 libuv
    alpine_need_lib libjemalloc.so.2 jemalloc
    if ! apk info -e lua5.1-lpeg >/dev/null 2>&1; then add_pkg lua5.1-lpeg; fi
  else
    have cc || add_pkg clang
    have make || add_pkg make
    have fzf || add_pkg fzf
    have rg || add_pkg ripgrep
    have node || add_pkg nodejs
    have npm || add_pkg npm
    have tree-sitter || add_pkg tree-sitter
    have taplo || add_pkg taplo
    have lua-language-server || add_pkg lua-language-server
    have ruff || add_pkg ruff
    nvim_ok || add_pkg neovim
  fi
}

set_priv() {
  PRIV=""
  if [ "$PLATFORM" = termux ]; then
    PRIV=""
  elif have sudo; then
    PRIV=sudo
  elif have doas; then
    PRIV=doas
  fi
}

print_install_commands() {
  case "$PLATFORM" in
    ubuntu)
      if [ -n "$PRIV" ]; then
        printf '  %s apt-get update\n' "$PRIV"
        printf '  %s apt-get install -y %s\n' "$PRIV" "$MISSING_PKGS"
      else
        printf '  apt-get update\n'
        printf '  apt-get install -y %s\n' "$MISSING_PKGS"
      fi
      ;;
    alpine)
      if [ -n "$PRIV" ]; then
        printf '  %s apk add --no-cache %s\n' "$PRIV" "$MISSING_PKGS"
      else
        printf '  apk add --no-cache %s\n' "$MISSING_PKGS"
      fi
      ;;
    termux)
      printf '  pkg update\n'
      printf '  pkg install -y %s\n' "$MISSING_PKGS"
      ;;
  esac
}

run_install() {
  case "$PLATFORM" in
    ubuntu)
      if [ -z "$PRIV" ]; then
        printf 'No hay sudo ni doas; instalá los paquetes con apt-get como root.\n' >&2
        return 1
      fi
      "$PRIV" apt-get update && "$PRIV" apt-get install -y "$@"
      ;;
    alpine)
      if [ -z "$PRIV" ]; then
        printf 'No hay sudo ni doas; instalá los paquetes con apk como root.\n' >&2
        return 1
      fi
      "$PRIV" apk add --no-cache "$@"
      ;;
    termux)
      pkg update && pkg install -y "$@"
      ;;
  esac
}

ensure_system_packages() {
  collect_missing
  if [ -z "$MISSING_PKGS" ]; then
    return 0
  fi
  set_priv
  printf 'Hay que instalar: %s\n' "$MISSING_PKGS"
  if [ "$PLATFORM" != termux ]; then
    if [ "$PRIV" = sudo ]; then
      printf 'Aviso: se necesita SUDO (se pedirá tu contraseña).\n'
    elif [ "$PRIV" = doas ]; then
      printf 'Aviso: se necesita doas (se pedirá tu contraseña).\n'
    else
      printf 'Aviso: no se encontró sudo ni doas; hace falta privilegio para instalar.\n'
    fi
  fi

  RESPUESTA=""
  if ( : </dev/tty ) 2>/dev/null; then
    printf '¿Deseas instalar ahora? [s/N] ' >/dev/tty
    if IFS= read -r RESPUESTA </dev/tty; then :; else RESPUESTA=""; fi
  else
    printf 'Sin TTY para preguntar; no se instaló nada.\n'
  fi

  case "$RESPUESTA" in
    s|S|si|sí|SI|Sí|y|Y|yes|YES)
      if [ -z "$PRIV" ] && [ "$PLATFORM" != termux ]; then
        printf 'Ejecutá como root:\n'
        print_install_commands
        exit 1
      fi
      if ! run_install $MISSING_PKGS; then
        printf 'Falló la instalación de paquetes del sistema.\n' >&2
        exit 1
      fi
      collect_missing
      if [ -n "$MISSING_PKGS" ]; then
        printf 'Después de instalar siguen faltando: %s\n' "$MISSING_PKGS" >&2
        print_install_commands >&2
        exit 1
      fi
      ;;
    *)
      printf 'No se instaló nada. Ejecutá estos comandos y volvé a correr install.sh:\n'
      print_install_commands
      exit 1
      ;;
  esac
}

script_dir() {
  case "$0" in
    */*) printf '%s\n' "${0%/*}" ;;
    *) printf '.\n' ;;
  esac
}

is_own_clone() {
  [ -d "$CONFIG/.git" ] || return 1
  [ -f "$CONFIG/init.lua" ] || return 1
  [ -f "$CONFIG/nvim-pack-lock.json" ] || return 1
  CLONE_ORIGIN=$(git -C "$CONFIG" remote get-url origin 2>/dev/null || true)
  [ -n "$CLONE_ORIGIN" ] || return 1
  if [ "$CLONE_ORIGIN" = "$SRC" ] || [ "$CLONE_ORIGIN" = "$REPO_URL" ]; then
    return 0
  fi
  case "$CLONE_ORIGIN" in
    *github.com[:/]braiidev/my-nvim|*github.com[:/]braiidev/my-nvim.git) return 0 ;;
  esac
  return 1
}

data_has_legacy() {
  [ -d "$DATA_DIR" ] || return 1
  for d in "$DATA_DIR"/site/pack/*/start/*; do
    [ -d "$d" ] && return 0
  done
  for f in "$DATA_DIR"/site/parser/*.so; do
    [ -e "$f" ] && return 0
  done
  [ -d "$DATA_DIR/site/queries" ] && [ -n "$(ls "$DATA_DIR/site/queries" 2>/dev/null)" ] && return 0
  [ -d "$DATA_DIR/site/after" ] && [ -n "$(ls "$DATA_DIR/site/after" 2>/dev/null)" ] && return 0
  return 1
}

data_nonempty() {
  if [ -L "$DATA_DIR" ] || [ -f "$DATA_DIR" ]; then
    return 0
  fi
  [ -d "$DATA_DIR" ] && [ -n "$(ls -A "$DATA_DIR" 2>/dev/null)" ]
}

mask_url() {
  printf '%s' "$1" | sed -E 's#(://)[^/@]+@#\1***@#'
}

describe_config() {
  if [ -L "$CONFIG" ]; then
    printf 'enlace simbólico -> %s' "$(readlink "$CONFIG" 2>/dev/null || true)"
  elif [ -d "$CONFIG/.git" ]; then
    _o=$(mask_url "$(git -C "$CONFIG" remote get-url origin 2>/dev/null || printf 'sin origin')")
    _h=$(git -C "$CONFIG" rev-parse --short HEAD 2>/dev/null || printf 'sin commit')
    _d=$(git -C "$CONFIG" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
    _s=$(du -sh "$CONFIG" 2>/dev/null | awk '{print $1}')
    printf 'clone git de %s @ %s (cambios locales: %s), %s' "$_o" "$_h" "$_d" "${_s:-?}"
  elif [ -d "$CONFIG" ]; then
    _n=$(find "$CONFIG" -type f 2>/dev/null | wc -l | tr -d ' ')
    _s=$(du -sh "$CONFIG" 2>/dev/null | awk '{print $1}')
    printf 'directorio sin git (%s archivos), %s' "$_n" "${_s:-?}"
  else
    _s=$(du -sh "$CONFIG" 2>/dev/null | awk '{print $1}')
    printf 'archivo, %s' "${_s:-?}"
  fi
}

describe_data() {
  _s=$(du -sh "$DATA_DIR" 2>/dev/null | awk '{print $1}')
  _ac=0
  _nombres=""
  for d in "$DATA_DIR"/site/pack/*/start/*; do
    [ -d "$d" ] || continue
    _ac=$((_ac + 1))
    if [ "$_ac" -le 5 ]; then
      _b=${d##*/}
      _nombres="${_nombres:+$_nombres, }$_b"
    fi
  done
  _pc=0
  for f in "$DATA_DIR"/site/parser/*.so; do
    [ -e "$f" ] && _pc=$((_pc + 1))
  done
  _out="${_s:-?}"
  if [ "$_ac" -gt 0 ]; then
    if [ "$_ac" -gt 5 ]; then
      _nombres="$_nombres, ..."
    fi
    _out="$_out, $_ac plugins legacy auto-cargados ($_nombres)"
  fi
  if [ "$_pc" -gt 0 ]; then
    _out="$_out, $_pc parsers legacy"
  fi
  if [ -d "$DATA_DIR/site/queries" ] && [ -n "$(ls "$DATA_DIR/site/queries" 2>/dev/null)" ]; then
    _out="$_out, queries legacy"
  fi
  printf '%s' "$_out"
}

unique_backup_path() {
  _base=$1
  _cand="$_base.bak-$TS"
  _n=2
  while [ -e "$_cand" ] || [ -L "$_cand" ]; do
    _cand="$_base.bak-$TS-$_n"
    _n=$((_n + 1))
  done
  printf '%s\n' "$_cand"
}

migrate_foreign_if_needed() {
  CONFIG_IS_OWN=0
  CONFIG_FOREIGN=0
  DATA_FOREIGN=0
  if [ -d "$CONFIG/.git" ] && is_own_clone; then
    CONFIG_IS_OWN=1
  fi
  if [ "$CONFIG_IS_OWN" -eq 0 ] && { [ -e "$CONFIG" ] || [ -L "$CONFIG" ]; }; then
    if [ ! -d "$CONFIG" ] || [ -n "$(ls -A "$CONFIG" 2>/dev/null)" ]; then
      CONFIG_FOREIGN=1
    fi
  fi
  if [ "$CONFIG_IS_OWN" -eq 0 ] && { [ -e "$DATA_DIR" ] || [ -L "$DATA_DIR" ]; }; then
    if data_nonempty; then
      if [ "$CONFIG_FOREIGN" -eq 1 ]; then
        DATA_FOREIGN=1
      elif data_has_legacy; then
        DATA_FOREIGN=1
      fi
    fi
  fi
  if [ "$CONFIG_FOREIGN" -eq 0 ] && [ "$DATA_FOREIGN" -eq 0 ]; then
    return 0
  fi

  printf '\nSe encontró una configuración de Neovim existente:\n'
  if [ "$CONFIG_FOREIGN" -eq 1 ]; then
    printf '  Config: %s — %s\n' "$CONFIG" "$(describe_config)"
  fi
  if [ "$DATA_FOREIGN" -eq 1 ]; then
    printf '  Datos:  %s — %s\n' "$DATA_DIR" "$(describe_data)"
  fi
  printf 'Se instalará my-nvim sobre tu configuración actual: %s' "$CONFIG"
  if [ "$DATA_FOREIGN" -eq 1 ]; then
    printf ' y datos en %s' "$DATA_DIR"
  fi
  printf '.\n'
  printf 'Se recomienda conservar un backup (renombra a .bak-<fecha>; reversible).\n'
  printf '¿Deseas conservar un backup o eliminar (aviso: eliminar NO es reversible)?\n'
  printf '  [B] Conservar backup (recomendado)\n'
  printf '  [E] Eliminar (NO reversible)\n'
  printf '  [C] Cancelar\n'

  MIG_ACCION=""
  while :; do
    RESPUESTA=""
    if ( : </dev/tty ) 2>/dev/null; then
      printf 'Opción [B/E/C] (Enter = B): ' >/dev/tty
      if IFS= read -r RESPUESTA </dev/tty; then :; else RESPUESTA=""; fi
    else
      printf 'Sin TTY: se conserva backup por seguridad.\n'
      RESPUESTA=b
    fi
    case "$RESPUESTA" in
      ''|b|B|backup|conservar|s|S|si|sí)
        MIG_ACCION=backup
        break
        ;;
      e|E|eliminar|borrar|delete)
        MIG_ACCION=eliminar
        break
        ;;
      c|C|cancelar|cancel)
        printf 'Cancelado; no se tocó la configuración existente.\n'
        exit 1
        ;;
      *)
        if ( : </dev/tty ) 2>/dev/null; then
          printf 'Opción inválida.\n' >/dev/tty
        else
          MIG_ACCION=backup
          break
        fi
        ;;
    esac
  done

  TS=$(date +%Y%m%d-%H%M%S)
  if [ "$MIG_ACCION" = eliminar ]; then
    if [ "$CONFIG_FOREIGN" -eq 1 ]; then
      printf 'Eliminando %s (irreversible)...\n' "$CONFIG"
      rm -rf "$CONFIG" || {
        printf 'Error: no se pudo eliminar %s.\n' "$CONFIG" >&2
        exit 1
      }
    fi
    if [ "$DATA_FOREIGN" -eq 1 ]; then
      printf 'Eliminando %s (irreversible)...\n' "$DATA_DIR"
      rm -rf "$DATA_DIR" || {
        printf 'Error: no se pudo eliminar %s.\n' "$DATA_DIR" >&2
        exit 1
      }
    fi
    return 0
  fi

  BAK_CONFIG=""
  BAK_DATA=""
  if [ "$CONFIG_FOREIGN" -eq 1 ]; then
    BAK_CONFIG=$(unique_backup_path "$CONFIG")
    mv "$CONFIG" "$BAK_CONFIG" || {
      printf 'Error: no se pudo mover %s a %s.\n' "$CONFIG" "$BAK_CONFIG" >&2
      exit 1
    }
    printf 'Backup de config: %s\n' "$BAK_CONFIG"
  fi
  if [ "$DATA_FOREIGN" -eq 1 ]; then
    BAK_DATA=$(unique_backup_path "$DATA_DIR")
    mv "$DATA_DIR" "$BAK_DATA" || {
      printf 'Error: no se pudo mover %s a %s.\n' "$DATA_DIR" "$BAK_DATA" >&2
      exit 1
    }
    printf 'Backup de datos:  %s\n' "$BAK_DATA"
  fi
  printf 'Restauración: ver README («Convivencia con una configuración existente»).\n'
}

resolve_repo() {
  LOCAL=0
  LOCAL_DIR=$(script_dir)
  if [ -f "$LOCAL_DIR/init.lua" ] && [ -f "$LOCAL_DIR/nvim-pack-lock.json" ] &&
    [ -d "$LOCAL_DIR/lua/core" ]; then
    LOCAL=1
    SRC=$(cd "$LOCAL_DIR" && pwd -P)
  else
    SRC="$REPO_URL"
  fi

  migrate_foreign_if_needed

  if [ -d "$CONFIG/.git" ]; then
    if ! is_own_clone; then
      printf 'Error: %s es un repo ajeno (no es clone de braiidev/my-nvim); no lo toco.\n' "$CONFIG" >&2
      exit 1
    fi
    if [ "$LOCAL" -eq 1 ] && [ "$(cd "$CONFIG" && pwd -P)" = "$SRC" ]; then
      printf 'Config local: %s (sin clone/update)\n' "$CONFIG"
      manifest_add "$CONFIG"
      manifest_add "$DATA_DIR"
      return 0
    fi
    printf 'Actualizando %s (ff-only)...\n' "$CONFIG"
    git -C "$CONFIG" fetch origin "$BRANCH" || {
      printf 'Error: git fetch falló.\n' >&2
      exit 1
    }
    git -C "$CONFIG" merge --ff-only FETCH_HEAD || {
      printf 'Error: no se pudo actualizar con ff-only.\n' >&2
      exit 1
    }
    manifest_add "$CONFIG"
    manifest_add "$DATA_DIR"
    return 0
  fi
  if [ -e "$CONFIG" ] && [ ! -d "$CONFIG" ]; then
    printf 'Error: %s existe y no es un directorio.\n' "$CONFIG" >&2
    exit 1
  fi
  if [ -d "$CONFIG" ] && [ -n "$(ls -A "$CONFIG" 2>/dev/null)" ]; then
    printf 'Error: %s quedó con contenido inesperado; no lo toco.\n' "$CONFIG" >&2
    exit 1
  fi

  PARENT=${CONFIG%/*}
  if [ "$PARENT" != "$CONFIG" ] && [ -n "$PARENT" ]; then
    mkdir -p "$PARENT" || {
      printf 'Error: no se pudo crear %s.\n' "$PARENT" >&2
      exit 1
    }
  fi
  printf 'Clonando %s (rama %s) en %s...\n' "$SRC" "$BRANCH" "$CONFIG"
  git clone --branch "$BRANCH" -- "$SRC" "$CONFIG" || {
    printf 'Error: git clone falló.\n' >&2
    exit 1
  }
  manifest_add "$CONFIG"
}

nvim_ok() {
  have nvim || return 1
  NV_LINE=$(nvim --version 2>/dev/null | head -n 1)
  NV_VER=${NV_LINE#NVIM v}
  NV_VER=${NV_VER%%-*}
  NV_MAJOR=${NV_VER%%.*}
  NV_REST=${NV_VER#*.}
  NV_MINOR=${NV_REST%%.*}
  case "$NV_MAJOR" in ''|*[!0-9]*) return 1 ;; esac
  case "$NV_MINOR" in ''|*[!0-9]*) return 1 ;; esac
  if [ "$NV_MAJOR" -gt 0 ]; then
    return 0
  fi
  [ "$NV_MINOR" -ge 12 ]
}

install_nvim_ubuntu() {
  PRE_OPT=0
  [ -e "$HOME/.local/opt/nvim-linux-x86_64" ] && PRE_OPT=1
  PRE_BIN=0
  { [ -e "$LOCAL_BIN/nvim" ] || [ -L "$LOCAL_BIN/nvim" ]; } && PRE_BIN=1
  printf 'Instalando Neovim %s (tar oficial) en %s...\n' "$NVIM_VERSION" "$HOME/.local/opt/nvim-linux-x86_64"
  mkdir -p "$HOME/.local/opt" "$LOCAL_BIN" || {
    printf 'Error: no se pudo crear %s o %s.\n' "$HOME/.local/opt" "$LOCAL_BIN" >&2
    exit 1
  }
  fetch_tmp "$NVIM_URL"
  verify_tmp_sha "$NVIM_TAR_SHA" "nvim-linux-x86_64.tar.gz"
  XDIR=$(mktemp -d "$HOME/.local/opt/nvim.XXXXXX") || {
    printf 'Error: mktemp falló.\n' >&2
    exit 1
  }
  if ! tar xzf "$TMP_CURRENT" -C "$XDIR"; then
    rm -rf "$XDIR"
    printf 'Error: no se pudo extraer Neovim.\n' >&2
    exit 1
  fi
  cleanup_tmp
  if [ ! -x "$XDIR/nvim-linux-x86_64/bin/nvim" ]; then
    rm -rf "$XDIR"
    printf 'Error: layout inesperado del tar de Neovim.\n' >&2
    exit 1
  fi
  rm -rf "$HOME/.local/opt/nvim-linux-x86_64"
  mv "$XDIR/nvim-linux-x86_64" "$HOME/.local/opt/nvim-linux-x86_64" || {
    rm -rf "$XDIR"
    printf 'Error: no se pudo mover Neovim a %s.\n' "$HOME/.local/opt/nvim-linux-x86_64" >&2
    exit 1
  }
  rmdir "$XDIR" 2>/dev/null || true
  ln -sf "$HOME/.local/opt/nvim-linux-x86_64/bin/nvim" "$LOCAL_BIN/nvim" || {
    printf 'Error: no se pudo crear el symlink %s/nvim.\n' "$LOCAL_BIN" >&2
    exit 1
  }
  [ "$PRE_OPT" -eq 0 ] && manifest_add "$HOME/.local/opt/nvim-linux-x86_64"
  [ "$PRE_BIN" -eq 0 ] && manifest_add "$LOCAL_BIN/nvim"
  refresh_cmd_cache
}

install_nvim_alpine() {
  PRE_OPT=0
  [ -e "$HOME/.local/opt/nvim" ] && PRE_OPT=1
  PRE_BIN=0
  { [ -e "$LOCAL_BIN/nvim" ] || [ -L "$LOCAL_BIN/nvim" ]; } && PRE_BIN=1
  printf 'Instalando Neovim %s + libtree-sitter desde APKs edge en %s...\n' "$NVIM_ALPINE_VERSION" "$HOME/.local/opt/nvim"
  mkdir -p "$HOME/.local/opt" "$LOCAL_BIN" || {
    printf 'Error: no se pudo crear %s o %s.\n' "$HOME/.local/opt" "$LOCAL_BIN" >&2
    exit 1
  }
  XDIR=$(mktemp -d "$HOME/.local/opt/nvim.XXXXXX") || {
    printf 'Error: mktemp falló.\n' >&2
    exit 1
  }
  fetch_tmp "$NVIM_ALPINE_URL"
  verify_tmp_sha "$NVIM_ALPINE_SHA" "neovim-${NVIM_ALPINE_VERSION}.apk"
  if ! tar xzf "$TMP_CURRENT" -C "$XDIR"; then
    rm -rf "$XDIR"
    printf 'Error: no se pudo extraer neovim APK.\n' >&2
    exit 1
  fi
  cleanup_tmp
  fetch_tmp "$TREE_SITTER_ALPINE_URL"
  verify_tmp_sha "$TREE_SITTER_ALPINE_SHA" "tree-sitter-0.27.1-r0.apk"
  if ! tar xzf "$TMP_CURRENT" -C "$XDIR"; then
    rm -rf "$XDIR"
    printf 'Error: no se pudo extraer tree-sitter APK.\n' >&2
    exit 1
  fi
  cleanup_tmp
  if [ ! -x "$XDIR/usr/bin/nvim" ] || [ ! -d "$XDIR/usr/share/nvim/runtime" ]; then
    rm -rf "$XDIR"
    printf 'Error: layout inesperado de los APKs de Neovim.\n' >&2
    exit 1
  fi
  rm -rf "$HOME/.local/opt/nvim"
  mv "$XDIR" "$HOME/.local/opt/nvim" || {
    rm -rf "$XDIR"
    printf 'Error: no se pudo mover Neovim a %s.\n' "$HOME/.local/opt/nvim" >&2
    exit 1
  }
  cat > "$LOCAL_BIN/nvim" <<'EOF'
#!/bin/sh
NVIM_OPT="$HOME/.local/opt/nvim"
LD_LIBRARY_PATH="$NVIM_OPT/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LD_LIBRARY_PATH
exec "$NVIM_OPT/usr/bin/nvim" "$@"
EOF
  chmod +x "$LOCAL_BIN/nvim"
  [ "$PRE_OPT" -eq 0 ] && manifest_add "$HOME/.local/opt/nvim"
  [ "$PRE_BIN" -eq 0 ] && manifest_add "$LOCAL_BIN/nvim"
  refresh_cmd_cache
}

ensure_nvim() {
  if nvim_ok; then
    printf 'Neovim: %s (OK >= 0.12)\n' "$NV_LINE"
    return 0
  fi
  case "$PLATFORM" in
    ubuntu) install_nvim_ubuntu ;;
    alpine) install_nvim_alpine ;;
    termux)
      printf 'Error: falta Neovim >= 0.12; instalá con: pkg install neovim\n' >&2
      exit 1
      ;;
  esac
  if ! nvim_ok; then
    printf 'Error: Neovim no quedó en >= 0.12 tras instalar.\n' >&2
    exit 1
  fi
  printf 'Neovim: %s (OK >= 0.12)\n' "$NV_LINE"
}

ensure_tree_sitter_ubuntu() {
  TS_LINE=$(tree-sitter --version 2>/dev/null || true)
  case "$TS_LINE" in
    "tree-sitter $TREE_SITTER_VERSION"*) return 0 ;;
  esac
  PRE_TS=0
  { [ -e "$LOCAL_BIN/tree-sitter" ] || [ -L "$LOCAL_BIN/tree-sitter" ]; } && PRE_TS=1
  printf 'Instalando tree-sitter %s en %s...\n' "$TREE_SITTER_VERSION" "$LOCAL_BIN/tree-sitter"
  fetch_tmp "$TREE_SITTER_URL"
  verify_tmp_sha "$TREE_SITTER_GZ_SHA" "tree-sitter-linux-x64.gz"
  gzip -dc "$TMP_CURRENT" > "$LOCAL_BIN/tree-sitter.tmp" || {
    cleanup_tmp
    printf 'Error: no se pudo descomprimir tree-sitter.\n' >&2
    exit 1
  }
  cleanup_tmp
  chmod +x "$LOCAL_BIN/tree-sitter.tmp"
  mv "$LOCAL_BIN/tree-sitter.tmp" "$LOCAL_BIN/tree-sitter"
  [ "$PRE_TS" -eq 0 ] && manifest_add "$LOCAL_BIN/tree-sitter"
  refresh_cmd_cache
}

ensure_uv_ubuntu() {
  UV_LINE=$(uv --version 2>/dev/null || true)
  case "$UV_LINE" in
    "uv $UV_VERSION"*) return 0 ;;
  esac
  PRE_UV=0
  { [ -e "$LOCAL_BIN/uv" ] || [ -L "$LOCAL_BIN/uv" ]; } && PRE_UV=1
  printf 'Instalando uv %s en %s...\n' "$UV_VERSION" "$LOCAL_BIN/uv"
  fetch_tmp "$UV_URL"
  verify_tmp_sha "$UV_TAR_SHA" "uv-x86_64-unknown-linux-gnu.tar.gz"
  XDIR=$(mktemp -d "$HOME/.local/opt/uv.XXXXXX") || {
    printf 'Error: mktemp falló.\n' >&2
    exit 1
  }
  if ! tar xzf "$TMP_CURRENT" -C "$XDIR"; then
    rm -rf "$XDIR"
    printf 'Error: no se pudo extraer uv.\n' >&2
    exit 1
  fi
  cleanup_tmp
  if [ ! -x "$XDIR/uv-x86_64-unknown-linux-gnu/uv" ]; then
    rm -rf "$XDIR"
    printf 'Error: layout inesperado del tar de uv.\n' >&2
    exit 1
  fi
  cp "$XDIR/uv-x86_64-unknown-linux-gnu/uv" "$LOCAL_BIN/uv.tmp" || {
    rm -rf "$XDIR"
    printf 'Error: no se pudo copiar uv.\n' >&2
    exit 1
  }
  chmod +x "$LOCAL_BIN/uv.tmp"
  mv "$LOCAL_BIN/uv.tmp" "$LOCAL_BIN/uv"
  rm -rf "$XDIR"
  [ "$PRE_UV" -eq 0 ] && manifest_add "$LOCAL_BIN/uv"
  refresh_cmd_cache
}

ensure_pyright_ruff_ubuntu() {
  PY_LINE=$(pyright --version 2>/dev/null || true)
  if [ "$PY_LINE" != "pyright $PYRIGHT_VERSION" ] || ! have pyright-langserver; then
    PRE_PY_DIR=0
    [ -e "$HOME/.local/share/uv/tools/pyright" ] && PRE_PY_DIR=1
    PRE_PY_BINS=""
    for b in pyright pyright-langserver pyright-python pyright-python-langserver; do
      { [ -e "$LOCAL_BIN/$b" ] || [ -L "$LOCAL_BIN/$b" ]; } && PRE_PY_BINS="$PRE_PY_BINS $b"
    done
    printf 'Instalando pyright %s con uv...\n' "$PYRIGHT_VERSION"
    UV_TOOL_BIN_DIR="$LOCAL_BIN" uv tool install --force "pyright==$PYRIGHT_VERSION" || {
      printf 'Error: uv tool install pyright falló.\n' >&2
      exit 1
    }
    [ "$PRE_PY_DIR" -eq 0 ] && manifest_add "$HOME/.local/share/uv/tools/pyright"
    for b in pyright pyright-langserver pyright-python pyright-python-langserver; do
      case " $PRE_PY_BINS " in
        *" $b "*) ;;
        *) manifest_add "$LOCAL_BIN/$b" ;;
      esac
    done
    refresh_cmd_cache
  fi
  R_LINE=$(ruff --version 2>/dev/null || true)
  if [ "$R_LINE" != "ruff $RUFF_VERSION" ]; then
    PRE_R_DIR=0
    [ -e "$HOME/.local/share/uv/tools/ruff" ] && PRE_R_DIR=1
    PRE_R_BIN=0
    { [ -e "$LOCAL_BIN/ruff" ] || [ -L "$LOCAL_BIN/ruff" ]; } && PRE_R_BIN=1
    printf 'Instalando ruff %s con uv...\n' "$RUFF_VERSION"
    UV_TOOL_BIN_DIR="$LOCAL_BIN" uv tool install --force "ruff==$RUFF_VERSION" || {
      printf 'Error: uv tool install ruff falló.\n' >&2
      exit 1
    }
    [ "$PRE_R_DIR" -eq 0 ] && manifest_add "$HOME/.local/share/uv/tools/ruff"
    [ "$PRE_R_BIN" -eq 0 ] && manifest_add "$LOCAL_BIN/ruff"
    refresh_cmd_cache
  fi
}

ensure_npm_tools_ubuntu() {
  NPM_MISSING=0
  for b in tsc typescript-language-server vscode-html-language-server \
    vscode-css-language-server vscode-json-language-server \
    emmet-language-server bash-language-server yaml-language-server; do
    if [ ! -x "$NPM_BIN/$b" ]; then
      NPM_MISSING=1
    fi
  done
  if [ "$NPM_MISSING" -eq 0 ]; then
    return 0
  fi
  npm_snapshot
  printf 'Instalando LSPs npm globales en %s...\n' "$NPM_BIN"
  npm install -g --prefix "$HOME/.npm-global" \
    typescript@6.0.2 \
    typescript-language-server@6.1.0 \
    vscode-langservers-extracted@4.10.0 \
    bash-language-server@5.8.1 \
    yaml-language-server@2.0.0 \
    @olrtg/emmet-language-server@2.8.0 || {
    printf 'Error: npm install falló.\n' >&2
    exit 1
  }
  npm_record_after
  refresh_cmd_cache
}

ensure_npm_tools_extra() {
  NPM_MISSING=0
  for b in pyright pyright-langserver tsc typescript-language-server \
    vscode-html-language-server vscode-css-language-server \
    vscode-json-language-server emmet-language-server \
    bash-language-server yaml-language-server; do
    if [ ! -x "$NPM_BIN/$b" ]; then
      NPM_MISSING=1
    fi
  done
  if [ "$NPM_MISSING" -eq 0 ]; then
    return 0
  fi
  npm_snapshot
  printf 'Instalando pyright + LSPs npm globales en %s...\n' "$NPM_BIN"
  npm install -g --prefix "$HOME/.npm-global" \
    "pyright@$PYRIGHT_VERSION" \
    typescript@6.0.2 \
    typescript-language-server@6.1.0 \
    vscode-langservers-extracted@4.10.0 \
    bash-language-server@5.8.1 \
    yaml-language-server@2.0.0 \
    @olrtg/emmet-language-server@2.8.0 || {
    printf 'Error: npm install falló.\n' >&2
    exit 1
  }
  npm_record_after
  refresh_cmd_cache
}

ensure_taplo_ubuntu() {
  TAPLO_LINE=$(taplo --version 2>/dev/null || true)
  case "$TAPLO_LINE" in
    "taplo $TAPLO_VERSION"*) return 0 ;;
  esac
  PRE_TAPLO=0
  { [ -e "$LOCAL_BIN/taplo" ] || [ -L "$LOCAL_BIN/taplo" ]; } && PRE_TAPLO=1
  printf 'Instalando taplo %s en %s...\n' "$TAPLO_VERSION" "$LOCAL_BIN/taplo"
  fetch_tmp "$TAPLO_URL"
  verify_tmp_sha "$TAPLO_GZ_SHA" "taplo-linux-x86_64.gz"
  gzip -dc "$TMP_CURRENT" > "$LOCAL_BIN/taplo.tmp" || {
    cleanup_tmp
    printf 'Error: no se pudo descomprimir taplo.\n' >&2
    exit 1
  }
  cleanup_tmp
  chmod +x "$LOCAL_BIN/taplo.tmp"
  mv "$LOCAL_BIN/taplo.tmp" "$LOCAL_BIN/taplo"
  [ "$PRE_TAPLO" -eq 0 ] && manifest_add "$LOCAL_BIN/taplo"
  refresh_cmd_cache
}

ensure_luals_ubuntu() {
  LUAL_BIN="$CONFIG/bin/lua-language-server/bin/lua-language-server"
  if [ -x "$LUAL_BIN" ] &&
    [ "$("$LUAL_BIN" --version 2>/dev/null || true)" = "$LUAL_VERSION" ]; then
    return 0
  fi
  printf 'Instalando lua-language-server %s en %s...\n' "$LUAL_VERSION" "$CONFIG/bin/lua-language-server"
  mkdir -p "$CONFIG/bin" || {
    printf 'Error: no se pudo crear %s/bin.\n' "$CONFIG" >&2
    exit 1
  }
  fetch_tmp "$LUAL_URL"
  verify_tmp_sha "$LUAL_TAR_SHA" "lua-language-server-$LUAL_VERSION.tar.gz"
  XDIR=$(mktemp -d "$CONFIG/bin/luals.XXXXXX") || {
    printf 'Error: mktemp falló.\n' >&2
    exit 1
  }
  if ! tar xzf "$TMP_CURRENT" -C "$XDIR"; then
    rm -rf "$XDIR"
    printf 'Error: no se pudo extraer lua-language-server.\n' >&2
    exit 1
  fi
  cleanup_tmp
  if [ ! -x "$XDIR/bin/lua-language-server" ]; then
    rm -rf "$XDIR"
    printf 'Error: layout inesperado del tar de lua-language-server.\n' >&2
    exit 1
  fi
  rm -rf "$CONFIG/bin/lua-language-server"
  mv "$XDIR" "$CONFIG/bin/lua-language-server" || {
    rm -rf "$XDIR"
    printf 'Error: no se pudo mover lua-language-server.\n' >&2
    exit 1
  }
}

ensure_user_deps() {
  mkdir -p "$LOCAL_BIN" "$HOME/.local/opt" "$CONFIG/bin" || {
    printf 'Error: no se pudieron crear directorios de usuario.\n' >&2
    exit 1
  }
  case "$PLATFORM" in
    ubuntu)
      ensure_tree_sitter_ubuntu
      ensure_uv_ubuntu
      ensure_pyright_ruff_ubuntu
      ensure_npm_tools_ubuntu
      ensure_taplo_ubuntu
      ensure_luals_ubuntu
      ;;
    alpine|termux)
      ensure_npm_tools_extra
      ;;
  esac
  refresh_cmd_cache
}

verify_binaries() {
  CHECK_FAIL=0
  for b in nvim git curl tar cc make fzf rg tree-sitter \
    pyright pyright-langserver ruff typescript-language-server \
    vscode-html-language-server vscode-css-language-server \
    vscode-json-language-server emmet-language-server \
    bash-language-server yaml-language-server taplo; do
    if ! have "$b"; then
      printf 'FALTA: %s\n' "$b"
      CHECK_FAIL=1
    fi
  done
  if [ "$PLATFORM" = ubuntu ] && ! have uv; then
    printf 'FALTA: uv\n'
    CHECK_FAIL=1
  fi
  if [ ! -x "$CONFIG/bin/lua-language-server/bin/lua-language-server" ] &&
    ! have lua-language-server; then
    printf 'FALTA: lua-language-server\n'
    CHECK_FAIL=1
  fi
  if [ "$CHECK_FAIL" -ne 0 ]; then
    printf 'Error: faltan binarios requeridos.\n' >&2
    exit 1
  fi
  printf 'Chequeo de binarios: OK\n'
}

bootstrap_nvim() {
  PRE_DATA=0
  [ -e "$DATA_DIR" ] && PRE_DATA=1
  PRE_PACK=0
  [ -e "$DATA_DIR/site/pack/core/opt" ] && PRE_PACK=1
  PRE_PARSER=0
  [ -e "$DATA_DIR/site/parser" ] && PRE_PARSER=1
  PRE_PARSER_INFO=0
  [ -e "$DATA_DIR/site/parser-info" ] && PRE_PARSER_INFO=1
  PRE_QUERIES=0
  [ -e "$DATA_DIR/site/queries" ] && PRE_QUERIES=1
  PRE_STATE=0
  [ -e "$NVIM_STATE" ] && PRE_STATE=1
  PRE_CACHE=0
  [ -e "$NVIM_CACHE" ] && PRE_CACHE=1
  printf 'Bootstrap: plugins (vim.pack) y parsers (treesitter) con nvim --headless...\n'
  if ! nvim --headless -c 'qa!'; then
    printf 'Error: falló el bootstrap de nvim.\n' >&2
    exit 1
  fi
  if [ "$PRE_DATA" -eq 0 ]; then
    [ -e "$DATA_DIR" ] && manifest_add "$DATA_DIR"
  else
    [ "$PRE_PACK" -eq 0 ] && [ -e "$DATA_DIR/site/pack/core/opt" ] &&
      manifest_add "$DATA_DIR/site/pack/core/opt"
    [ "$PRE_PARSER" -eq 0 ] && [ -e "$DATA_DIR/site/parser" ] &&
      manifest_add "$DATA_DIR/site/parser"
    [ "$PRE_PARSER_INFO" -eq 0 ] && [ -e "$DATA_DIR/site/parser-info" ] &&
      manifest_add "$DATA_DIR/site/parser-info"
    [ "$PRE_QUERIES" -eq 0 ] && [ -e "$DATA_DIR/site/queries" ] &&
      manifest_add "$DATA_DIR/site/queries"
  fi
  [ "$PRE_STATE" -eq 0 ] && [ -e "$NVIM_STATE" ] && manifest_add "$NVIM_STATE"
  [ "$PRE_CACHE" -eq 0 ] && [ -e "$NVIM_CACHE" ] && manifest_add "$NVIM_CACHE"
  printf '\n'
}

verify_nvim_smoke() {
  SMOKE_BASE=$(mktemp "${TMPDIR:-/tmp}/my-nvim-smoke.XXXXXX") || {
    printf 'Error: mktemp falló.\n' >&2
    exit 1
  }
  SMOKE_FILE="$SMOKE_BASE.lua"
  mv "$SMOKE_BASE" "$SMOKE_FILE" || {
    rm -f "$SMOKE_BASE"
    printf 'Error: no se pudo preparar el smoke.\n' >&2
    exit 1
  }
  cat > "$SMOKE_FILE" <<'LUA'
local msgs = {}
local fallas = {}
local function check(nombre, ok, valor)
  msgs[#msgs + 1] = nombre .. '=' .. (valor or (ok and 'true' or 'false'))
  if not ok then
    fallas[#fallas + 1] = nombre
  end
end
local function run()
  local bienvenida = vim.g.bdev_bienvenida == 1
  check('welcome', bienvenida, tostring(bienvenida))
  local ff = vim.fn.exists(':FzfLua')
  check('ff', ff == 2, tostring(ff))
  local ts = vim.fn.exists(':TSInstall')
  check('TSInstall', ts == 2, tostring(ts))
  local bc = vim.fn.exists(':BlinkCmp')
  check('BlinkCmp', bc == 2, tostring(bc))
  local rm = vim.fn.exists(':RenderMarkdown')
  check('RenderMarkdown', rm == 2, tostring(rm))
  local ke = vim.fn.maparg(',e', 'n') ~= ''
  check('keymap_e', ke, tostring(ke))
  local hm = vim.fn.maparg(',m', 'n') ~= '' and vim.fn.maparg(',h', 'n') ~= ''
  check('help_m', hm, tostring(hm))
  local langs = {
    'bash', 'css', 'html', 'javascript', 'json', 'lua', 'markdown',
    'markdown_inline', 'python', 'toml', 'tsx', 'typescript', 'yaml',
  }
  local n = 0
  for _, lang in ipairs(langs) do
    if pcall(vim.treesitter.language.add, lang) then
      n = n + 1
    end
  end
  check('parsers13', n == 13, tostring(n))
  io.write(table.concat(msgs, ' ') .. '\n')
  if #fallas > 0 then
    io.stderr:write('SMOKE_FALLA: ' .. table.concat(fallas, ',') .. '\n')
    vim.cmd('cquit 1')
  else
    vim.cmd('qa!')
  end
end
vim.api.nvim_create_autocmd('VimEnter', {
  once = true,
  callback = function()
    local ok, err = pcall(run)
    if not ok then
      io.stderr:write('SMOKE_ERROR: ' .. tostring(err) .. '\n')
      vim.cmd('cquit 1')
    end
  end,
})
LUA
  if ! nvim --headless -S "$SMOKE_FILE"; then
    printf 'Error: smoke de nvim falló.\n' >&2
    cleanup_tmp
    exit 1
  fi
  cleanup_tmp
}

path_notice() {
  NEED_PATH=0
  case ":$ORIG_PATH:" in
    *":$LOCAL_BIN:"*) ;;
    *) NEED_PATH=1 ;;
  esac
  case ":$ORIG_PATH:" in
    *":$NPM_BIN:"*) ;;
    *) NEED_PATH=1 ;;
  esac
  if [ "$NEED_PATH" -eq 1 ]; then
    printf 'my-nvim agrega ~/.local/bin y ~/.npm-global/bin al PATH de nvim automáticamente.\n'
    printf 'Para otros comandos en tu shell, agregá (no se modifica .bashrc):\n'
    printf '  export PATH="$HOME/.local/bin:$HOME/.npm-global/bin:$PATH"\n'
  fi
}

main() {
  case "${1:-}" in
    -h|--help)
      usage
      exit 0
      ;;
    '') ;;
    *)
      printf 'Opción no reconocida: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac

  PATH="$LOCAL_BIN:$NPM_BIN:${PATH:-}"
  export PATH

  detect_platform
  printf 'Plataforma: %s/%s\n' "$PLATFORM" "$ARCH"
  ensure_system_packages
  resolve_repo
  if [ ! -f "$CONFIG/init.lua" ] || [ ! -d "$CONFIG/lua/core" ]; then
    printf 'Error: %s no parece una config my-nvim válida.\n' "$CONFIG" >&2
    exit 1
  fi
  printf 'Config: %s\n' "$CONFIG"
  ensure_nvim
  ensure_user_deps
  verify_binaries
  bootstrap_nvim
  verify_nvim_smoke
  path_notice
  printf 'Instalación completa en %s\n' "$CONFIG"
}

main "$@"
