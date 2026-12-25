#!/bin/sh
# install.sh — instalador portable de my-nvim (P5).
# POSIX sh: corre en Ubuntu x86_64, Alpine i686 y Termux aarch64.

set -u

REPO_URL="${BDEV_REPO_URL:-https://github.com/braiidev/my-nvim.git}"
BRANCH="${BDEV_BRANCH:-main}"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/${NVIM_APPNAME:-nvim}"
LOCAL_BIN="$HOME/.local/bin"
NPM_BIN="$HOME/.npm-global/bin"
ORIG_PATH="${PATH:-}"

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
  else
    have cc || add_pkg clang
    have make || add_pkg make
    have fzf || add_pkg fzf
    have rg || add_pkg ripgrep
    have node || add_pkg nodejs
    have npm || add_pkg npm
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

  if [ -e "$CONFIG" ] && [ ! -d "$CONFIG" ]; then
    printf 'Error: %s existe y no es un directorio.\n' "$CONFIG" >&2
    exit 1
  fi

  if [ -d "$CONFIG" ]; then
    if [ -d "$CONFIG/.git" ]; then
      if ! is_own_clone; then
        printf 'Error: %s es un repo ajeno (no es clone de braiidev/my-nvim); no lo toco.\n' "$CONFIG" >&2
        exit 1
      fi
      if [ "$LOCAL" -eq 1 ] && [ "$(cd "$CONFIG" && pwd -P)" = "$SRC" ]; then
        printf 'Config local: %s (sin clone/update)\n' "$CONFIG"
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
      return 0
    fi
    if [ -n "$(ls -A "$CONFIG" 2>/dev/null)" ]; then
      printf 'Error: %s es un directorio ajeno (no vacío y no es clone de braiidev/my-nvim); no lo toco.\n' "$CONFIG" >&2
      exit 1
    fi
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

print_nvim_status() {
  if ! have nvim; then
    printf 'Neovim: no instalado (requiere >= 0.12)\n'
    return 0
  fi
  NV_LINE=$(nvim --version 2>/dev/null | head -n 1)
  if nvim_ok; then
    printf 'Neovim: %s (OK >= 0.12)\n' "$NV_LINE"
  else
    printf 'Neovim: %s (requiere >= 0.12)\n' "$NV_LINE"
  fi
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
    printf 'Para nuevas terminals, agregá a tu shell (no se modifica .bashrc):\n'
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
  print_nvim_status
  path_notice
  printf 'Repo listo en %s\n' "$CONFIG"
}

main "$@"
