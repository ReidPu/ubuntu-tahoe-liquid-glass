#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

ASSUME_YES=0
KEEP_THEMES=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Reverts changes made by install.sh using the baseline backup in:
  $BACKUP_DIR

Options:
  -y, --yes       Skip confirmation prompt
  --keep-themes   Keep downloaded MacTahoe/WhiteSur themes, icons, and cursors
  -h, --help      Show this help
EOF
}

for arg in "$@"; do
  case "$arg" in
    -y|--yes) ASSUME_YES=1 ;;
    --keep-themes) KEEP_THEMES=1 ;;
    -h|--help) usage; exit 0 ;;
    *) err "Unknown option: $arg"; usage; exit 2 ;;
  esac
done

require_non_root

step "Uninstall Ubuntu macOS Tahoe + Liquid Glass"

if [[ "$ASSUME_YES" -eq 0 && -t 0 ]]; then
  read -r -p "This will revert desktop themes, extensions, dual sessions, and GDM theme. Continue? [y/N]: " reply || true
  if [[ ! "$reply" =~ ^[Yy] ]]; then
    info "Cancelled by user."
    exit 0
  fi
fi

TARGET_USER="${USER:-$(id -un)}"

# 1. Remove dual Wayland sessions if installed
if [[ -f /usr/share/wayland-sessions/ubuntu-tahoe.desktop \
   || -f /usr/share/wayland-sessions/ubuntu-vanilla.desktop \
   || -f /usr/local/bin/ubuntu-profile-session ]]; then
  info "Removing dual Wayland session entries (requires sudo) ..."
  sudo rm -f /usr/share/wayland-sessions/ubuntu-tahoe.desktop \
             /usr/share/wayland-sessions/ubuntu-vanilla.desktop \
             /usr/local/bin/ubuntu-profile-session
  if dpkg-divert --list /usr/share/wayland-sessions/ubuntu.desktop | grep -q '/usr/share/wayland-sessions/ubuntu.desktop'; then
    sudo dpkg-divert --rename --remove /usr/share/wayland-sessions/ubuntu.desktop
  fi
  TARGET_UID="$(id -u "$TARGET_USER")"
  if command -v busctl >/dev/null 2>&1 \
     && sudo busctl call org.freedesktop.Accounts \
        "/org/freedesktop/Accounts/User${TARGET_UID}" \
        org.freedesktop.Accounts.User SetSession s "ubuntu" >/dev/null 2>&1; then
    ok "Restored AccountsService default session via DBus: ubuntu"
  else
    warn "DBus SetSession unavailable; updating /var/lib/AccountsService/users/$TARGET_USER directly ..."
    sudo python3 - "$TARGET_USER" <<'PY'
import sys
from pathlib import Path

p = Path("/var/lib/AccountsService/users") / sys.argv[1]
if not p.exists():
    raise SystemExit(0)
lines = p.read_text(encoding="utf-8").splitlines()
out = ["Session=ubuntu" if l.strip().startswith("Session=") else l for l in lines]
p.write_text("\n".join(out) + "\n", encoding="utf-8")
PY
    sudo chmod 0644 "/var/lib/AccountsService/users/$TARGET_USER" 2>/dev/null || true
    sudo systemctl try-reload-or-restart accounts-daemon >/dev/null 2>&1 || true
  fi
  ok "Stock ubuntu.desktop session restored."
fi

rm -f "$HOME/.local/bin/ubuntu-profile-switch"
if [[ -L "$HOME/.config/gtk-4.0" ]]; then
  rm -f "$HOME/.config/gtk-4.0"
fi
rm -rf "$HOME/.config/ubuntu-desktop-profiles"

# 2. Reset extension dconf subtrees added by this setup BEFORE restoring baseline
dconf reset -f /org/gnome/shell/extensions/liquid-glass/ || true
dconf reset -f /org/gnome/shell/extensions/dhruva/ || true

# 3. Restore pre-install dconf baseline (if available)
if [[ -d "$BACKUP_DIR/dconf" ]]; then
  info "Restoring pre-install dconf settings from $BACKUP_DIR/dconf ..."
  restore_tree() {
    local name="$1"
    local path="$2"
    local f="$BACKUP_DIR/dconf/${name}.ini"
    if [[ -f "$f" ]]; then
      dconf reset -f "$path" || true
      if [[ -s "$f" ]]; then
        dconf load "$path" < "$f" || true
      fi
    fi
  }
  restore_tree "interface"       "/org/gnome/desktop/interface/"
  restore_tree "wm-preferences"  "/org/gnome/desktop/wm/preferences/"
  restore_tree "mutter"          "/org/gnome/mutter/"
  restore_tree "shell"           "/org/gnome/shell/"
  restore_tree "background"      "/org/gnome/desktop/background/"
  restore_tree "break-reminders" "/org/gnome/desktop/break-reminders/"
  ok "Baseline dconf settings restored."
else
  warn "No dconf baseline found at $BACKUP_DIR/dconf; resetting break-reminders fade-screen to default."
  gsettings reset org.gnome.desktop.break-reminders.movement fade-screen 2>/dev/null || true
  gsettings reset org.gnome.desktop.break-reminders.eyesight fade-screen 2>/dev/null || true
fi

# 4. Remove only extensions installed by this project (never pre-existing ones)
for uuid in "$LG_UUID" "$DHRUVA_UUID" "$FTO_UUID"; do
  if [[ -d "$EXT_DIR/$uuid" ]]; then
    rm -rf "$EXT_DIR/$uuid"
    info "Removed extension: $uuid"
  fi
done

if [[ -f "$BACKUP_DIR/installed-extensions.txt" ]]; then
  while IFS= read -r uuid; do
    [[ -n "$uuid" ]] || continue
    if [[ -f "$BACKUP_DIR/preexisting-extensions.txt" ]] \
       && grep -qxF "$uuid" "$BACKUP_DIR/preexisting-extensions.txt"; then
      continue
    fi
    if [[ -d "$EXT_DIR/$uuid" ]]; then
      rm -rf "$EXT_DIR/$uuid"
      info "Removed installed extension: $uuid"
    fi
  done < "$BACKUP_DIR/installed-extensions.txt"
fi

# 5. Restore ~/.config/gtk-4.0
if [[ -f "$BACKUP_DIR/gtk-4.0-state.txt" ]]; then
  gtk4_state="$(cat "$BACKUP_DIR/gtk-4.0-state.txt")"
  rm -rf "$HOME/.config/gtk-4.0"
  if [[ "$gtk4_state" == "PRESENT" && -e "$BACKUP_DIR/gtk-4.0-orig" ]]; then
    cp -a "$BACKUP_DIR/gtk-4.0-orig" "$HOME/.config/gtk-4.0"
    ok "Restored original ~/.config/gtk-4.0."
  else
    ok "Cleaned ~/.config/gtk-4.0 (none existed before install)."
  fi
else
  rm -f "$HOME/.config/gtk-4.0/tahoe-gtk4-overrides.css"
fi

# 6. Remove themes, icons, cursors (unless --keep-themes)
if [[ "$KEEP_THEMES" -eq 0 ]]; then
  rm -rf "$HOME/.themes/MacTahoe-Dark"*
  rm -rf "$HOME/.local/share/icons/MacTahoe" \
         "$HOME/.local/share/icons/MacTahoe-dark" \
         "$HOME/.local/share/icons/MacTahoe-light" \
         "$HOME/.local/share/icons/WhiteSur-cursors"
  ok "Removed MacTahoe themes/icons and WhiteSur cursors."
else
  info "Keeping themes, icons, and cursors (--keep-themes)."
fi

# 7. Restore original GDM gresource and remove Tahoe system wallpapers
YARU_GR="/usr/share/gnome-shell/theme/Yaru/gnome-shell-theme.gresource"
BAK_GR="$BACKUP_DIR/gnome-shell-theme.gresource.orig"
if [[ -f "$BAK_GR" ]]; then
  info "Restoring original GDM gresource (requires sudo) ..."
  sudo cp -a "$BAK_GR" "$YARU_GR"
  ok "Original GDM login screen restored."
fi
if [[ -d /usr/share/backgrounds/Tahoe || -f /usr/share/gnome-background-properties/Tahoe.xml ]]; then
  info "Removing system Tahoe wallpapers (requires sudo) ..."
  sudo rm -rf /usr/share/backgrounds/Tahoe /usr/share/gnome-background-properties/Tahoe.xml
  ok "System Tahoe wallpapers removed."
fi

echo ""
ok "Uninstall complete! Please log out and log back in to finish reverting GNOME Shell."
