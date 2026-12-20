#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

usage() {
  cat <<EOF
Usage: $(basename "$0") [--force] [--help]

Installs pinned upstream visual assets:
  - MacTahoe GTK3/GTK4/Shell theme (dark, blue, rounded, normal)
  - GTK4 overrides (self-contained copy, leaves gtk-Dark.css untouched)
  - MacTahoe icon theme (+ Ubuntu Circle Show Apps icon)
  - WhiteSur cursors
  - Tahoe 5K wallpapers -> /usr/share/backgrounds/Tahoe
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

step "Step 2: Install themes, icons, cursors, and Tahoe wallpapers"

REPOS_DIR="$CACHE_DIR/repos"
mkdir -p "$REPOS_DIR" "$HOME/.themes" "$HOME/.local/share/icons"

# 1. MacTahoe GTK + Shell theme
clone_pinned "$MACTAHOE_GTK_REPO" "$MACTAHOE_GTK_SHA" "$REPOS_DIR/MacTahoe-gtk-theme"
info "Installing MacTahoe-Dark-blue theme ..."
(
  cd "$REPOS_DIR/MacTahoe-gtk-theme"
  bash ./install.sh -d "$HOME/.themes" -c dark -t blue -l --round --shell -i simple -normal
)
ok "MacTahoe-Dark-blue theme installed."

# 2. GTK4 overrides (unlink MacTahoe's gtk.css/gtk-dark.css symlinks first so gtk-Dark.css is NEVER overwritten)
GTK4_DIR="$HOME/.config/gtk-4.0"
if [[ ! -f "$GTK4_DIR/gtk-Dark.css" ]]; then
  err "Expected $GTK4_DIR/gtk-Dark.css after MacTahoe -l install, but it was not found."
  exit 1
fi
rm -f "$GTK4_DIR/gtk.css" "$GTK4_DIR/gtk-dark.css" "$GTK4_DIR/tahoe-gtk4-overrides.css"
cp -f "$REPO_ROOT/styles/tahoe-gtk4-overrides.css" "$GTK4_DIR/tahoe-gtk4-overrides.css"
cat > "$GTK4_DIR/gtk.css" <<'EOF'
@import url("gtk-Dark.css");
@import url("tahoe-gtk4-overrides.css");
EOF
cp -f "$GTK4_DIR/gtk.css" "$GTK4_DIR/gtk-dark.css"
GTK_DARK_SIZE="$(wc -c < "$GTK4_DIR/gtk-Dark.css")"
if [[ "$GTK_DARK_SIZE" -le 10000 ]]; then
  err "$GTK4_DIR/gtk-Dark.css looks truncated (${GTK_DARK_SIZE} bytes); aborting."
  exit 1
fi
ok "GTK4 overrides installed (gtk-Dark.css untouched)."

# 3. MacTahoe icon theme + Ubuntu Circle Show Apps icon
clone_pinned "$MACTAHOE_ICON_REPO" "$MACTAHOE_ICON_SHA" "$REPOS_DIR/MacTahoe-icon-theme"
info "Installing MacTahoe icon theme ..."
(
  cd "$REPOS_DIR/MacTahoe-icon-theme"
  bash ./install.sh -d "$HOME/.local/share/icons" -t default
)

UBUNTU_APP_GRID_SVG="/usr/share/icons/Yaru/scalable/actions/view-app-grid-ubuntu-symbolic.svg"
if [[ -f "$UBUNTU_APP_GRID_SVG" ]]; then
  for theme in MacTahoe MacTahoe-dark; do
    tdir="$HOME/.local/share/icons/$theme"
    [[ -d "$tdir" ]] || continue
    for rel in \
      "actions/symbolic/view-app-grid-symbolic.svg" \
      "actions/24/view-app-grid.svg" \
      "apps/scalable/view-app-grid.svg"; do
      mkdir -p "$tdir/$(dirname "$rel")"
      rm -f "$tdir/$rel"
      cp -f "$UBUNTU_APP_GRID_SVG" "$tdir/$rel"
    done
    if command -v gtk-update-icon-cache >/dev/null 2>&1; then
      gtk-update-icon-cache -f -t "$tdir" >/dev/null 2>&1 || true
    fi
  done
  ok "Ubuntu Circle Show Apps icon applied to MacTahoe icons."
else
  warn "Ubuntu app-grid icon not found at $UBUNTU_APP_GRID_SVG; keeping default MacTahoe icon."
fi

# 4. WhiteSur cursors
clone_pinned "$WHITESUR_CURSORS_REPO" "$WHITESUR_CURSORS_SHA" "$REPOS_DIR/WhiteSur-cursors"
info "Installing WhiteSur-cursors ..."
(
  cd "$REPOS_DIR/WhiteSur-cursors"
  bash ./install.sh
)
ok "WhiteSur-cursors installed."

# 5. Tahoe 5K wallpapers
clone_pinned "$TAHOE_WALLS_REPO" "$TAHOE_WALLS_SHA" "$REPOS_DIR/GNOME-macOS-Tahoe"
WALL_SRC="$REPOS_DIR/GNOME-macOS-Tahoe/.config/walls"
if [[ ! -d "$WALL_SRC/Tahoe" || ! -f "$WALL_SRC/Tahoe.xml" ]]; then
  err "Tahoe wallpaper assets not found in $WALL_SRC."
  exit 1
fi
info "Installing Tahoe wallpapers into /usr/share/backgrounds/Tahoe ..."
sudo mkdir -p /usr/share/backgrounds /usr/share/gnome-background-properties
sudo rm -rf /usr/share/backgrounds/Tahoe
sudo cp -r "$WALL_SRC/Tahoe" /usr/share/backgrounds/Tahoe
sudo cp -f "$WALL_SRC/Tahoe.xml" /usr/share/gnome-background-properties/Tahoe.xml
ok "Tahoe wallpapers installed (selectable in Settings -> Appearance -> Background)."
