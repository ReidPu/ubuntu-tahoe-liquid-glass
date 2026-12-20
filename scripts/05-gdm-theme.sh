#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

BG_IMG="/usr/share/backgrounds/Tahoe/Tahoe-5k-dark.jpg"

usage() {
  cat <<EOF
Usage: $(basename "$0") [--gdm-wallpaper <path>] [--force] [--help]

Themes the GDM login screen using WhiteSur-gtk-theme tweaks.sh (-g -b).
Automatically backs up /usr/share/gnome-shell/theme/Yaru/gnome-shell-theme.gresource
once and verifies the compiled gresource (auto-restoring on failure).
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --gdm-wallpaper)
      shift
      [[ $# -gt 0 ]] || { err "--gdm-wallpaper requires an image path"; exit 2; }
      BG_IMG="$1"
      ;;
    --force) FORCE_INSTALL=1 ;;
    -h|--help) usage; exit 0 ;;
    *) err "Unknown option: $1"; usage; exit 2 ;;
  esac
  shift
done

require_non_root
preflight_check

step "Step 5: Apply WhiteSur GDM login screen theme"

if [[ ! -f "$BG_IMG" ]]; then
  err "GDM wallpaper image not found: $BG_IMG"
  exit 1
fi

YARU_GR="/usr/share/gnome-shell/theme/Yaru/gnome-shell-theme.gresource"
BAK_GR="$BACKUP_DIR/gnome-shell-theme.gresource.orig"

if [[ ! -f "$YARU_GR" ]]; then
  err "Expected system GDM gresource not found: $YARU_GR"
  exit 1
fi

mkdir -p "$BACKUP_DIR"
if [[ ! -f "$BAK_GR" ]]; then
  cp -a "$YARU_GR" "$BAK_GR"
  info "Backed up original GDM gresource to $BAK_GR"
else
  info "Existing GDM gresource backup preserved at $BAK_GR"
fi

REPOS_DIR="$CACHE_DIR/repos"
clone_pinned "$WHITESUR_GTK_REPO" "$WHITESUR_GTK_SHA" "$REPOS_DIR/WhiteSur-gtk-theme"

restore_gdm() {
  warn "Restoring original GDM gresource from $BAK_GR ..."
  sudo cp -a "$BAK_GR" "$YARU_GR"
}

info "Running WhiteSur GDM tweaks with wallpaper: $BG_IMG"
if ! sudo bash "$REPOS_DIR/WhiteSur-gtk-theme/tweaks.sh" -g -b "$BG_IMG" --silent-mode; then
  restore_gdm
  err "WhiteSur GDM installation failed; original gresource restored."
  exit 1
fi

if [[ ! -s "$YARU_GR" ]]; then
  restore_gdm
  err "Compiled GDM gresource is missing or empty; original restored."
  exit 1
fi

RESOURCES="$(gresource list "$YARU_GR")"
if ! grep -q "/org/gnome/shell/theme/gdm.css" <<< "$RESOURCES" \
   || ! grep -q "/org/gnome/shell/theme/Yaru/gnome-shell.css" <<< "$RESOURCES"; then
  restore_gdm
  err "Compiled GDM gresource missing expected CSS entries; original restored."
  exit 1
fi

ok "GDM login screen themed and verified cleanly."
