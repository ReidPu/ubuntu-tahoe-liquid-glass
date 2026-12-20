#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

usage() {
  cat <<EOF
Usage: $(basename "$0") [--force] [--help]

Creates an idempotent pre-install baseline backup in:
  $BACKUP_DIR

Backs up dconf trees (interface, wm/preferences, mutter, shell, background,
break-reminders), ~/.config/gtk-4.0, and the list of pre-existing user
extensions. If a backup already exists, it is never overwritten.
EOF
}

for arg in "$@"; do
  case "$arg" in
    --force) FORCE_INSTALL=1 ;;
    -h|--help) usage; exit 0 ;;
    *) err "Unknown option: $arg"; usage; exit 2 ;;
  esac
done

require_non_root
preflight_check

step "Step 0: Pre-install baseline backup"

if ! command -v dconf >/dev/null 2>&1; then
  err "'dconf' command not found. Run scripts/01-deps.sh first (installs dconf-cli)."
  exit 1
fi

if [[ -f "$BACKUP_DIR/timestamp.txt" ]]; then
  info "Baseline backup already exists ($(cat "$BACKUP_DIR/timestamp.txt")): $BACKUP_DIR"
  info "Refusing to overwrite original clean baseline."
  exit 0
fi

mkdir -p "$BACKUP_DIR/dconf"

dump_tree() {
  local name="$1"
  local path="$2"
  dconf dump "$path" > "$BACKUP_DIR/dconf/${name}.ini"
}

dump_tree "interface"        "/org/gnome/desktop/interface/"
dump_tree "wm-preferences"   "/org/gnome/desktop/wm/preferences/"
dump_tree "mutter"           "/org/gnome/mutter/"
dump_tree "shell"            "/org/gnome/shell/"
dump_tree "background"       "/org/gnome/desktop/background/"
dump_tree "break-reminders"  "/org/gnome/desktop/break-reminders/"

if [[ -e "$HOME/.config/gtk-4.0" || -L "$HOME/.config/gtk-4.0" ]]; then
  cp -a "$HOME/.config/gtk-4.0" "$BACKUP_DIR/gtk-4.0-orig"
  printf 'PRESENT\n' > "$BACKUP_DIR/gtk-4.0-state.txt"
else
  printf 'NONE\n' > "$BACKUP_DIR/gtk-4.0-state.txt"
fi

# Record pre-existing user extensions so uninstall.sh never removes them.
: > "$BACKUP_DIR/preexisting-extensions.txt"
if [[ -d "$EXT_DIR" ]]; then
  for d in "$EXT_DIR"/*; do
    [[ -e "$d" ]] || continue
    basename "$d" >> "$BACKUP_DIR/preexisting-extensions.txt"
  done
  sort -u -o "$BACKUP_DIR/preexisting-extensions.txt" "$BACKUP_DIR/preexisting-extensions.txt"
fi
touch "$BACKUP_DIR/installed-extensions.txt"

date -Iseconds > "$BACKUP_DIR/timestamp.txt"
ok "Baseline backup saved to $BACKUP_DIR"
