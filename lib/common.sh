#!/usr/bin/env bash
# Shared constants and helpers for ubuntu-tahoe-liquid-glass.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT

STATE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/ubuntu-tahoe-liquid-glass"
BACKUP_DIR="$STATE_DIR/backup"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/ubuntu-tahoe-liquid-glass"
EXT_DIR="$HOME/.local/share/gnome-shell/extensions"
export STATE_DIR BACKUP_DIR CACHE_DIR EXT_DIR

# Verified upstream repositories and pinned commit SHAs (Ubuntu 26.04 / GNOME 50)
export MACTAHOE_GTK_REPO="https://github.com/vinceliuice/MacTahoe-gtk-theme.git"
export MACTAHOE_GTK_SHA="1e45e19f510edb8cde18fa84d6cd5319f60b086b"

export MACTAHOE_ICON_REPO="https://github.com/vinceliuice/MacTahoe-icon-theme.git"
export MACTAHOE_ICON_SHA="839848b9a8a38a92a6936e30c4abe35cc6f2546d"

export WHITESUR_CURSORS_REPO="https://github.com/vinceliuice/WhiteSur-cursors.git"
export WHITESUR_CURSORS_SHA="e190baf618ed95ee217d2fd45589bd309b37672b"

export WHITESUR_GTK_REPO="https://github.com/vinceliuice/WhiteSur-gtk-theme.git"
export WHITESUR_GTK_SHA="d5782652d412137e26fb8ff55b55a5572e4c6995"

export TAHOE_WALLS_REPO="https://github.com/kayozxo/GNOME-macOS-Tahoe.git"
export TAHOE_WALLS_SHA="6eb17c244fdefb02e81e77128ac5f1be1bb162ee"

export LIQUID_GLASS_REPO="https://github.com/ryohsuke1231/liquid-glass.git"
export LIQUID_GLASS_SHA="daece891f125dc8c0a5a13155f7ac3e0880b16fe"

export DHRUVA_REPO="https://github.com/narkagni/dhruva.git"
export DHRUVA_SHA="74b298dc37bdff5da2b7d29a96695d247bd244b9"

# Extension UUIDs
export LG_UUID="liquid-glass@thinkingcoding1231.gmail.com"
export DHRUVA_UUID="dhruva@narkagni"
export FTO_UUID="focus-tiling-opacity@local"
export BMS_UUID="blur-my-shell@aunetx"
export USER_THEME_UUID="user-theme@gnome-shell-extensions.gcampax.github.com"

export CURATED_EXTS=(
  "compiz-windows-effect@hermes83.github.com"
  "Vitals@CoreCoding.com"
)
export FULL_EXTRA_EXTS=(
  "tilingshell@ferrarodomenico.com"
  "CoverflowAltTab@palatis.blogspot.com"
  "tasks-in-panel@fthx"
  "add-to-desktop@tommimon.github.com"
  "gnome-ui-tune@itstime.tech"
)
export CONFLICTING_EXTS=(
  "ubuntu-dock@ubuntu.com"
  "tiling-assistant@ubuntu.com"
  "compiz-alike-magic-lamp-effect@hermes83.github.com"
  "dash2dock-lite@icedman.github.com"
)

# Color logging helpers (disabled automatically when stdout is not a TTY)
if [[ -t 1 ]]; then
  _C_BLUE=$'\033[1;34m'
  _C_GREEN=$'\033[1;32m'
  _C_YELLOW=$'\033[1;33m'
  _C_RED=$'\033[1;31m'
  _C_BOLD=$'\033[1m'
  _C_RESET=$'\033[0m'
else
  _C_BLUE="" _C_GREEN="" _C_YELLOW="" _C_RED="" _C_BOLD="" _C_RESET=""
fi

step() { printf '\n%s==> %s%s\n' "$_C_BOLD" "$*" "$_C_RESET"; }
info() { printf '%s[INFO]%s %s\n' "$_C_BLUE" "$_C_RESET" "$*"; }
ok()   { printf '%s[ OK ]%s %s\n' "$_C_GREEN" "$_C_RESET" "$*"; }
warn() { printf '%s[WARN]%s %s\n' "$_C_YELLOW" "$_C_RESET" "$*" >&2; }
err()  { printf '%s[ERR ]%s %s\n' "$_C_RED" "$_C_RESET" "$*" >&2; }

require_non_root() {
  if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    err "Do not run this script with sudo or as root."
    err "dconf and ~/.local settings must target your normal desktop user; sudo is invoked only when needed."
    exit 1
  fi
}

preflight_check() {
  local force="${FORCE_INSTALL:-0}"
  local ok_env=1

  if [[ -r /etc/os-release ]]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    if [[ "${ID:-}" != "ubuntu" || "${VERSION_ID:-}" != 26.04* ]]; then
      warn "Detected ${PRETTY_NAME:-unknown OS}; scripts are tested on Ubuntu 26.04 LTS."
      ok_env=0
    fi
  else
    warn "Cannot read /etc/os-release; unable to verify Ubuntu version."
    ok_env=0
  fi

  if command -v gnome-shell >/dev/null 2>&1; then
    local gs_ver
    gs_ver="$(gnome-shell --version 2>/dev/null | grep -oE '[0-9]+' | head -n1 || true)"
    if [[ "$gs_ver" != "50" ]]; then
      warn "Detected GNOME Shell major version '${gs_ver:-unknown}'; scripts are pinned for GNOME Shell 50."
      ok_env=0
    fi
  else
    warn "gnome-shell binary not found."
    ok_env=0
  fi

  if [[ "${XDG_SESSION_TYPE:-}" != "wayland" ]]; then
    warn "XDG_SESSION_TYPE is '${XDG_SESSION_TYPE:-unset}' (expected 'wayland')."
    ok_env=0
  fi

  for cmd in dconf gnome-extensions python3; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
      warn "Required command '$cmd' is not yet available (install dependencies with scripts/01-deps.sh)."
    fi
  done

  if [[ "$ok_env" -eq 0 && "$force" != "1" ]]; then
    err "Environment check failed. Re-run with --force to continue anyway."
    exit 1
  fi
  if [[ "$ok_env" -eq 1 ]]; then
    ok "Preflight check passed (Ubuntu 26.04 / GNOME Shell 50 / Wayland)."
  else
    warn "Continuing with --force despite environment mismatch."
  fi
}

clone_pinned() {
  local repo_url="$1"
  local sha="$2"
  local dest="$3"

  if [[ -d "$dest/.git" ]]; then
    local cur_sha
    cur_sha="$(git -C "$dest" rev-parse HEAD 2>/dev/null || true)"
    if [[ "$cur_sha" == "$sha" ]]; then
      info "Using cached repo at pinned commit $sha: $dest"
      return 0
    fi
    info "Updating cached repo $dest to pinned commit $sha ..."
    git -C "$dest" fetch --depth=1 origin "$sha" 2>/dev/null || git -C "$dest" fetch origin
    git -C "$dest" checkout --detach --force "$sha"
  else
    rm -rf "$dest"
    mkdir -p "$(dirname "$dest")"
    info "Cloning $repo_url @ $sha ..."
    git clone --no-checkout "$repo_url" "$dest"
    if ! git -C "$dest" checkout --detach "$sha" 2>/dev/null; then
      git -C "$dest" fetch --depth=1 origin "$sha"
      git -C "$dest" checkout --detach "$sha"
    fi
  fi

  local got_sha
  got_sha="$(git -C "$dest" rev-parse HEAD)"
  if [[ "$got_sha" != "$sha" ]]; then
    err "Pinned commit mismatch for $repo_url: expected $sha, got $got_sha"
    exit 1
  fi
}

extension_exists() {
  local uuid="$1"
  [[ -d "$EXT_DIR/$uuid" || -d "/usr/share/gnome-shell/extensions/$uuid" ]]
}

record_installed_extension() {
  local uuid="$1"
  mkdir -p "$BACKUP_DIR"
  local pre="$BACKUP_DIR/preexisting-extensions.txt"
  local inst="$BACKUP_DIR/installed-extensions.txt"
  touch "$pre" "$inst"

  if grep -qxF "$uuid" "$pre"; then
    return 0
  fi
  if ! grep -qxF "$uuid" "$inst"; then
    printf '%s\n' "$uuid" >> "$inst"
  fi
}

update_extension_lists() {
  local enable_csv="${1:-}"
  local disable_csv="${2:-}"
  python3 - "$enable_csv" "$disable_csv" <<'PY'
import ast
import subprocess
import sys

enable_csv, disable_csv = sys.argv[1], sys.argv[2]
to_enable = [x.strip() for x in enable_csv.split(",") if x.strip()]
to_disable = [x.strip() for x in disable_csv.split(",") if x.strip()]

def read_list(key):
    res = subprocess.run(["dconf", "read", key], text=True, capture_output=True)
    raw = res.stdout.strip()
    if res.returncode != 0 or not raw or raw == "@as []":
        return []
    val = ast.literal_eval(raw)
    return list(val) if isinstance(val, (list, tuple)) else []

def format_list(items):
    if not items:
        return "@as []"
    quoted = ", ".join("'" + s.replace("\\", "\\\\").replace("'", "\\'") + "'" for s in items)
    return f"[{quoted}]"

en_key = "/org/gnome/shell/enabled-extensions"
dis_key = "/org/gnome/shell/disabled-extensions"

enabled = list(dict.fromkeys(read_list(en_key)))
disabled = list(dict.fromkeys(read_list(dis_key)))

for uuid in to_enable:
    disabled = [x for x in disabled if x != uuid]
    if uuid not in enabled:
        enabled.append(uuid)

for uuid in to_disable:
    enabled = [x for x in enabled if x != uuid]
    if uuid not in disabled:
        disabled.append(uuid)

disabled = [x for x in disabled if x not in enabled]

subprocess.run(["dconf", "write", en_key, format_list(enabled)], check=True)
subprocess.run(["dconf", "write", dis_key, format_list(disabled)], check=True)
PY
}
