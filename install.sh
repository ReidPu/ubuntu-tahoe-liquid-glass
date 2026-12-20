#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

WITH_GDM=""
WITH_DUAL_SESSION=""
EXTRAS_MODE=""
GDM_WALLPAPER="/usr/share/backgrounds/Tahoe/Tahoe-5k-dark.jpg"
KEEP_WALLPAPER=0
ASSUME_YES=0
NON_INTERACTIVE=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Full modular installer for Ubuntu 26.04 (GNOME 50 Wayland) macOS Tahoe +
Liquid Glass desktop customization.

Options:
  --all                 Install everything non-interactively (all extras + GDM + dual-session)
  --core-only           Install only core Liquid Glass + Tahoe stack (no extras, GDM, or dual-session)
  --extras <mode>       Optional extensions: all | curated | none
  --with-gdm            Theme GDM login screen (WhiteSur + Tahoe wallpaper)
  --no-gdm              Skip GDM login screen theming
  --gdm-wallpaper PATH  Custom image for GDM login screen (requires --with-gdm / --all)
  --with-dual-session   Install isolated Tahoe vs Vanilla Wayland sessions on GDM
  --no-dual-session     Skip dual-session setup
  --keep-wallpaper      Do not change current desktop wallpaper
  -y, --yes             Accept defaults without interactive prompts
  --force               Bypass Ubuntu 26.04 / GNOME 50 / Wayland preflight check
  -h, --help            Show this help

Individual step scripts can also be executed standalone under ./scripts/:
  01-deps.sh -> 00-backup.sh -> 02-themes-wallpapers.sh -> 03-extensions.sh
  -> 04-patches-and-config.sh -> 05-gdm-theme.sh (opt) -> 06-dual-session.sh (opt)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --all)
      EXTRAS_MODE="all"
      WITH_GDM="1"
      WITH_DUAL_SESSION="1"
      NON_INTERACTIVE=1
      ;;
    --core-only)
      EXTRAS_MODE="none"
      WITH_GDM="0"
      WITH_DUAL_SESSION="0"
      NON_INTERACTIVE=1
      ;;
    --extras)
      shift
      [[ $# -gt 0 ]] || { err "--extras requires a value (all|curated|none)"; exit 2; }
      EXTRAS_MODE="$1"
      ;;
    --with-gdm) WITH_GDM="1" ;;
    --no-gdm) WITH_GDM="0" ;;
    --gdm-wallpaper)
      shift
      [[ $# -gt 0 ]] || { err "--gdm-wallpaper requires an image path"; exit 2; }
      GDM_WALLPAPER="$1"
      ;;
    --with-dual-session) WITH_DUAL_SESSION="1" ;;
    --no-dual-session) WITH_DUAL_SESSION="0" ;;
    --keep-wallpaper) KEEP_WALLPAPER=1 ;;
    -y|--yes) ASSUME_YES=1; NON_INTERACTIVE=1 ;;
    --force) FORCE_INSTALL=1 ;;
    -h|--help) usage; exit 0 ;;
    *) err "Unknown option: $1"; usage; exit 2 ;;
  esac
  shift
done

require_non_root
preflight_check

prompt_yn() {
  local prompt="$1"
  local default="${2:-Y}"
  local reply=""
  if [[ "$default" == "Y" ]]; then
    read -r -p "$prompt [Y/n]: " reply || true
    [[ -z "$reply" || "$reply" =~ ^[Yy] ]]
  else
    read -r -p "$prompt [y/N]: " reply || true
    [[ "$reply" =~ ^[Yy] ]]
  fi
}

echo "================================================================"
echo "  Ubuntu 26.04 (GNOME 50) macOS Tahoe + Liquid Glass Installer"
echo "================================================================"

if [[ "$NON_INTERACTIVE" -eq 0 && -t 0 ]]; then
  if [[ -z "$EXTRAS_MODE" ]]; then
    echo ""
    echo "Optional GNOME extension tier:"
    echo "  1) all     - Curated + Tiling Shell, CoverflowAltTab, tasks-in-panel, add-to-desktop, gnome-ui-tune (default)"
    echo "  2) curated - Only compiz-windows-effect + Vitals"
    echo "  3) none    - Core stack only (liquid-glass, dhruva, focus-tiling-opacity, blur-my-shell)"
    read -r -p "Select [1/2/3] (default 1): " choice || true
    case "${choice:-1}" in
      1|all) EXTRAS_MODE="all" ;;
      2|curated) EXTRAS_MODE="curated" ;;
      3|none) EXTRAS_MODE="none" ;;
      *) warn "Unrecognized choice '$choice', defaulting to 'all'."; EXTRAS_MODE="all" ;;
    esac
  fi

  if [[ -z "$WITH_GDM" ]]; then
    if prompt_yn "Theme GDM login screen with WhiteSur + Tahoe wallpaper?" "Y"; then
      WITH_GDM="1"
    else
      WITH_GDM="0"
    fi
  fi

  if [[ -z "$WITH_DUAL_SESSION" ]]; then
    if prompt_yn "Install isolated dual Wayland sessions (Ubuntu Tahoe vs Vanilla)?" "Y"; then
      WITH_DUAL_SESSION="1"
    else
      WITH_DUAL_SESSION="0"
    fi
  fi
else
  : "${EXTRAS_MODE:=all}"
  : "${WITH_GDM:=1}"
  : "${WITH_DUAL_SESSION:=1}"
fi

case "$EXTRAS_MODE" in
  all|curated|none) ;;
  *) err "Invalid --extras mode: $EXTRAS_MODE (expected all|curated|none)"; exit 2 ;;
esac

echo ""
info "Plan:"
info "  Extra extensions : $EXTRAS_MODE"
info "  GDM login theme  : $([[ "$WITH_GDM" == "1" ]] && echo "yes ($GDM_WALLPAPER)" || echo "no")"
info "  Dual sessions    : $([[ "$WITH_DUAL_SESSION" == "1" ]] && echo "yes" || echo "no")"
info "  Desktop wallpaper: $([[ "$KEEP_WALLPAPER" -eq 1 ]] && echo "keep current" || echo "Tahoe-5k-dark.jpg")"
echo ""

if [[ "$NON_INTERACTIVE" -eq 0 && "$ASSUME_YES" -eq 0 && -t 0 ]]; then
  if ! prompt_yn "Proceed with installation?" "Y"; then
    info "Cancelled by user."
    exit 0
  fi
fi

FORCE_FLAG=()
[[ "${FORCE_INSTALL:-0}" == "1" ]] && FORCE_FLAG+=(--force)

WALL_FLAG=()
[[ "$KEEP_WALLPAPER" -eq 1 ]] && WALL_FLAG+=(--keep-wallpaper)

on_install_error() {
  local exit_code="$?"
  echo "" >&2
  echo "================================================================" >&2
  err "Installation aborted with exit code ${exit_code}."
  err "Do NOT log out yet — review the error message above and re-run ./install.sh."
  echo "================================================================" >&2
}
trap on_install_error ERR

# Install APT dependencies first so dconf/python3/git/xmllint are guaranteed ready.
bash "$REPO_ROOT/scripts/01-deps.sh" "${FORCE_FLAG[@]}"
bash "$REPO_ROOT/scripts/00-backup.sh" "${FORCE_FLAG[@]}"
bash "$REPO_ROOT/scripts/02-themes-wallpapers.sh" "${FORCE_FLAG[@]}"
bash "$REPO_ROOT/scripts/03-extensions.sh" --extras "$EXTRAS_MODE" "${FORCE_FLAG[@]}"
bash "$REPO_ROOT/scripts/04-patches-and-config.sh" "${WALL_FLAG[@]}" "${FORCE_FLAG[@]}"

if [[ "$WITH_GDM" == "1" ]]; then
  bash "$REPO_ROOT/scripts/05-gdm-theme.sh" --gdm-wallpaper "$GDM_WALLPAPER" "${FORCE_FLAG[@]}"
fi

if [[ "$WITH_DUAL_SESSION" == "1" ]]; then
  bash "$REPO_ROOT/scripts/06-dual-session.sh" "${FORCE_FLAG[@]}"
fi

echo ""
echo "================================================================"
ok "Installation complete!"
echo "================================================================"
echo ""
echo "Next steps (please log out and log back in — this script will NOT log you out):"
if [[ "$WITH_DUAL_SESSION" == "1" ]]; then
  echo "  1. Log out, pick 'Ubuntu (macOS Tahoe)' on the login screen (gear icon), and sign in."
else
  echo "  1. Log out and sign back in so GNOME Shell 50 loads all new extensions and shaders."
fi
echo "  2. Verify:"
echo "     - Pill top bar, dark-tinted Quick Settings, and frosted Calendar/Notification cards."
echo "     - Dhruva Dock hover zoom, magic-lamp minimize, and right-click preview border (zero gap)."
echo "     - Alt+Space opens the built-in glass Launcher; Super+Space keeps your input switcher."
echo "     - Overview & App Grid show blurred wallpaper (blur-my-shell Overview+AppFolder only)."
echo "  3. Optional: set your Weather city inside Liquid Glass Preferences."
echo "  4. To revert everything cleanly later: ./uninstall.sh"
