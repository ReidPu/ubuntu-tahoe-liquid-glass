#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

KEEP_WALLPAPER=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [--keep-wallpaper] [--force] [--help]

Applies local source patches (extraPopupGlassManager.js + ThumbnailFrameEffect
shader + PeekManager 1:1 alignment) and writes tuned dconf settings for:
  - GTK / Shell / Icon / Cursor theme & window button layout
  - Tahoe 5K dark wallpaper (unless --keep-wallpaper)
  - liquid-glass (pill top bar, dark-tinted popups, desktop menu, clock,
    widgets, built-in Alt+Space launcher)
  - dhruva (dock-only mode, native magic-lamp, tuned fluid hover zoom)
  - blur-my-shell (Overview + AppFolder ONLY, zero conflicts)
  - Vitals (if installed)

Preserves the user's pinned Dock favorite-apps and input-source shortcuts.
EOF
}

for arg in "$@"; do
  case "$arg" in
    --keep-wallpaper) KEEP_WALLPAPER=1 ;;
    --force) FORCE_INSTALL=1 ;;
    -h|--help) usage; exit 0 ;;
    *) err "Unknown option: $arg"; usage; exit 2 ;;
  esac
done

require_non_root
preflight_check

step "Step 4: Apply local extension patches & tuned configuration"

# 1. Apply local patches to liquid-glass and dhruva
info "Applying local patches to liquid-glass and dhruva ..."
python3 "$REPO_ROOT/patches/patch-liquid-glass-dhruva.py"
python3 "$REPO_ROOT/patches/patch-liquid-glass-dhruva.py" --check
ok "Local patches applied and verified."

# 2. Interface / WM / Mutter / User Theme (preserves favorite-apps & input shortcuts)
dconf write /org/gnome/desktop/interface/gtk-theme "'MacTahoe-Dark-blue'"
dconf write /org/gnome/desktop/interface/icon-theme "'MacTahoe-dark'"
dconf write /org/gnome/desktop/interface/cursor-theme "'WhiteSur-cursors'"
dconf write /org/gnome/desktop/interface/color-scheme "'prefer-dark'"
dconf write /org/gnome/desktop/interface/accent-color "'blue'"
dconf write /org/gnome/desktop/interface/enable-hot-corners "true"
dconf write /org/gnome/desktop/wm/preferences/button-layout "'close,minimize,maximize:'"
dconf write /org/gnome/mutter/center-new-windows "true"
dconf write /org/gnome/shell/extensions/user-theme/name "'MacTahoe-Dark-blue'"

# Prevent screen-fade break reminder dimming over translucent glass surfaces
dconf write /org/gnome/desktop/break-reminders/movement/fade-screen "false"
dconf write /org/gnome/desktop/break-reminders/eyesight/fade-screen "false"

# 3. Desktop wallpaper (optional keep)
if [[ "$KEEP_WALLPAPER" -eq 0 && -f /usr/share/backgrounds/Tahoe/Tahoe-5k-dark.jpg ]]; then
  dconf write /org/gnome/desktop/background/picture-uri "'file:///usr/share/backgrounds/Tahoe/Tahoe-5k-dark.jpg'"
  dconf write /org/gnome/desktop/background/picture-uri-dark "'file:///usr/share/backgrounds/Tahoe/Tahoe-5k-dark.jpg'"
  ok "Desktop wallpaper set to Tahoe-5k-dark.jpg."
else
  info "Keeping existing desktop wallpaper."
fi

# 4. Liquid Glass configuration (clean defaults; no screen-specific positions or extra menus)
LG_ROOT="/org/gnome/shell/extensions/liquid-glass"
dconf write "$LG_ROOT/blur-method" "0"
dconf write "$LG_ROOT/blur-my-shell-override" "false"
dconf write "$LG_ROOT/enable-blur-my-shell" "true"
dconf write "$LG_ROOT/enable-application-glass" "false"
dconf write "$LG_ROOT/enable-dock-glass" "true"
dconf write "$LG_ROOT/enable-keyboard-menu-glass" "true"
dconf write "$LG_ROOT/enable-menu-animation" "true"
dconf write "$LG_ROOT/enable-menu-glass" "true"
dconf write "$LG_ROOT/enable-notification-glass" "true"
dconf write "$LG_ROOT/enable-osd-glass" "true"
dconf write "$LG_ROOT/enable-quick-settings-glass" "true"
dconf write "$LG_ROOT/enable-vitals-menu-glass" "true"
dconf write "$LG_ROOT/dock-space-edge" "12"
dconf write "$LG_ROOT/dock-space-far" "10"

# Top bar pill + dark-tinted popups (adaptive text color OFF to prevent Vitals flicker)
dconf write "$LG_ROOT/top-bar-style" "'pill'"
dconf write "$LG_ROOT/top-bar-tint-color" "'#141418'"
dconf write "$LG_ROOT/top-bar-tint-strength" "0.34"
dconf write "$LG_ROOT/top-bar-enable-adaptive-text-color" "false"
dconf write "$LG_ROOT/top-bar-adaptive-text-preference" "'auto'"

dconf write "$LG_ROOT/quick-settings-apply-to" "0"
dconf write "$LG_ROOT/quick-settings-corner-radius" "33.0"
dconf write "$LG_ROOT/quick-settings-tint-color" "'#141418'"
dconf write "$LG_ROOT/quick-settings-tint-strength" "0.38"
dconf write "$LG_ROOT/quick-settings-enable-adaptive-text-color" "false"

dconf write "$LG_ROOT/menu-grow-from-button" "true"
dconf write "$LG_ROOT/menu-tint-color" "'#141418'"
dconf write "$LG_ROOT/menu-tint-strength" "0.38"
dconf write "$LG_ROOT/menu-enable-adaptive-text-color" "false"

dconf write "$LG_ROOT/panel-menu-tint-color" "'#141418'"
dconf write "$LG_ROOT/panel-menu-tint-strength" "0.38"
dconf write "$LG_ROOT/panel-menu-enable-adaptive-text-color" "false"

# Clearer desktop right-click menu glass (also mirrored by Dhruva right-click menu patch)
dconf write "$LG_ROOT/enable-desktop-menu-glass" "true"
dconf write "$LG_ROOT/desktop-menu-blur-radius" "6"
dconf write "$LG_ROOT/desktop-menu-content-opacity" "0.68"
dconf write "$LG_ROOT/desktop-menu-corner-radius" "16.0"
dconf write "$LG_ROOT/desktop-menu-outline-enabled" "false"
dconf write "$LG_ROOT/desktop-menu-tint-color" "'#141418'"
dconf write "$LG_ROOT/desktop-menu-tint-strength" "0.14"

# Desktop glass clock
dconf write "$LG_ROOT/enable-glass-clock" "true"
dconf write "$LG_ROOT/glass-clock-size" "240"
dconf write "$LG_ROOT/glass-clock-height" "1.5"
dconf write "$LG_ROOT/glass-clock-position" "'bottom-left'"
dconf write "$LG_ROOT/glass-clock-show-date" "true"

# Desktop widgets
dconf write "$LG_ROOT/enable-desktop-widgets" "true"
dconf write "$LG_ROOT/desktop-widgets" "['weather', 'events', 'media']"
dconf write "$LG_ROOT/desktop-widgets-position" "'top-right'"
dconf write "$LG_ROOT/desktop-widget-tint-color" "'#141418'"
dconf write "$LG_ROOT/desktop-widget-tint-strength" "0.36"
dconf write "$LG_ROOT/desktop-widget-enable-adaptive-text-color" "false"

# Built-in glass Launcher on Alt+Space (preserves Super+Space input switcher)
dconf write "$LG_ROOT/enable-launcher" "true"
dconf write "$LG_ROOT/launcher-shortcut" "['<Alt>space']"
dconf write "$LG_ROOT/launcher-corner-radius" "28.0"
dconf write "$LG_ROOT/launcher-tint-color" "'#141418'"
dconf write "$LG_ROOT/launcher-tint-strength" "0.42"
dconf write "$LG_ROOT/launcher-enable-adaptive-text-color" "false"

# 5. Dhruva configuration (dock-only mode, native magic-lamp, tuned fluid hover zoom)
DH_ROOT="/org/gnome/shell/extensions/dhruva"
dconf write "$DH_ROOT/blur-enabled" "false"
dconf write "$DH_ROOT/dynamic-panel" "false"
dconf write "$DH_ROOT/hybrid-panel-mode" "false"
dconf write "$DH_ROOT/start-menu" "false"
dconf write "$DH_ROOT/show-clock" "false"
dconf write "$DH_ROOT/show-music" "false"
dconf write "$DH_ROOT/show-music-pill" "false"
dconf write "$DH_ROOT/show-trash" "false"
dconf write "$DH_ROOT/dock-position" "'BOTTOM'"
dconf write "$DH_ROOT/icon-alignment" "'CENTER'"
dconf write "$DH_ROOT/icon-size" "38"
dconf write "$DH_ROOT/hide-mode" "'intelligent'"
dconf write "$DH_ROOT/hover-zoom" "true"
dconf write "$DH_ROOT/hover-zoom-style" "'fluid'"
dconf write "$DH_ROOT/hover-zoom-factor" "1.2"
dconf write "$DH_ROOT/hover-zoom-rise" "8"
dconf write "$DH_ROOT/hover-zoom-radius" "2.5"
dconf write "$DH_ROOT/hover-zoom-gap-factor" "1.6"
dconf write "$DH_ROOT/minimize-effect" "'magic-lamp'"
dconf write "$DH_ROOT/window-effect-speed" "400"
dconf write "$DH_ROOT/use-old-grid-icon" "true"
dconf write "$DH_ROOT/grid-button-position" "'END'"
dconf write "$DH_ROOT/background-color" "'#141418'"
dconf write "$DH_ROOT/background-opacity" "52"
dconf write "$DH_ROOT/stroke-color" "'#ffffff'"
dconf write "$DH_ROOT/stroke-opacity" "24"
dconf write "$DH_ROOT/stroke-width" "1"

# 6. Blur my Shell configuration (STRICTLY Overview + AppFolder only)
BMS_ROOT="/org/gnome/shell/extensions/blur-my-shell"
dconf write "$BMS_ROOT/overview/blur" "true"
dconf write "$BMS_ROOT/overview/style-components" "3"
dconf write "$BMS_ROOT/appfolder/blur" "true"
dconf write "$BMS_ROOT/appfolder/override-background" "true"
dconf write "$BMS_ROOT/appfolder/style-dialogs" "2"
for mod in panel dash-to-dock popup applications lockscreen screenshot window-list coverflow-alt-tab; do
  dconf write "$BMS_ROOT/$mod/blur" "false"
done

# 7. Vitals tuning (if installed)
if extension_exists "Vitals@CoreCoding.com"; then
  VT_ROOT="/org/gnome/shell/extensions/vitals"
  dconf write "$VT_ROOT/hot-sensors" "['_processor_usage_', '_memory_usage_', '__network-rx_max__', '__temperature_avg__']"
  dconf write "$VT_ROOT/position-in-panel" "0"
  dconf write "$VT_ROOT/update-time" "2"
  dconf write "$VT_ROOT/show-battery" "false"
fi

# 7b. tasks-in-panel tuning (keep clock centered, hide user/favorites/recent/workspaces-bar)
if extension_exists "tasks-in-panel@fthx"; then
  TP_ROOT="/org/gnome/shell/extensions/tasks-in-panel"
  dconf write "$TP_ROOT/move-date" "false"
  dconf write "$TP_ROOT/show-user-id" "false"
  dconf write "$TP_ROOT/show-favorites-menu" "false"
  dconf write "$TP_ROOT/show-recent-apps-menu" "false"
  dconf write "$TP_ROOT/show-workspaces-bar" "false"
  dconf write "$TP_ROOT/show-activities" "true"
  dconf write "$TP_ROOT/show-active-workspace" "true"
  dconf write "$TP_ROOT/show-focused-window" "true"
  dconf write "$TP_ROOT/show-window-icon" "true"
  dconf write "$TP_ROOT/show-window-app" "false"
  dconf write "$TP_ROOT/show-window-title" "false"
  dconf write "$TP_ROOT/show-plus-minus" "false"
  dconf write "$TP_ROOT/show-show-desktop" "false"
  dconf write "$TP_ROOT/center-tasks" "false"
  dconf write "$TP_ROOT/accent-panel" "false"
  dconf write "$TP_ROOT/use-background-color" "false"
  dconf write "$TP_ROOT/light-style" "true"
fi

# 7c. compiz-windows-effect preset (if installed)
if extension_exists "compiz-windows-effect@hermes83.github.com"; then
  dconf write /org/gnome/shell/extensions/com/github/hermes83/compiz-windows-effect/preset "'R'"
fi

# 7d. Tiling Shell tuning (disable top-edge Snap Assistant layout bar when dragging windows)
if extension_exists "tilingshell@ferrarodomenico.com"; then
  TS_ROOT="/org/gnome/shell/extensions/tilingshell"
  dconf write "$TS_ROOT/enable-snap-assist" "false"
  dconf write "$TS_ROOT/enable-window-border" "false"
  dconf write "$TS_ROOT/enable-smart-window-border-radius" "true"
  dconf write "$TS_ROOT/edge-tiling-mode" "'adaptive'"
  dconf write "$TS_ROOT/enable-blur-selected-tilepreview" "true"
  dconf write "$TS_ROOT/enable-blur-snap-assistant" "true"
fi

# 8. Enable installed extensions and disable conflicting ones (strictly disjoint)
TO_ENABLE=()
for uuid in "$USER_THEME_UUID" "$FTO_UUID" "$LG_UUID" "$DHRUVA_UUID" "$BMS_UUID" "${CURATED_EXTS[@]}" "${FULL_EXTRA_EXTS[@]}"; do
  if extension_exists "$uuid"; then
    TO_ENABLE+=("$uuid")
  fi
done

dconf write /org/gnome/shell/disable-user-extensions "false"
ENABLE_CSV="$(IFS=,; echo "${TO_ENABLE[*]}")"
DISABLE_CSV="$(IFS=,; echo "${CONFLICTING_EXTS[*]}")"
update_extension_lists "$ENABLE_CSV" "$DISABLE_CSV"

ok "Configured extensions (enabled ${#TO_ENABLE[@]} installed target extensions; disabled conflicting dock/magic-lamp/tiling extensions)."
info "If desktop widgets show a weather prompt, set your city inside Liquid Glass Preferences."
