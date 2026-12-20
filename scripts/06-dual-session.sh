#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

usage() {
  cat <<EOF
Usage: $(basename "$0") [--force] [--help]

Installs isolated dual Wayland login sessions on GDM:
  - Ubuntu (macOS Tahoe)
  - Ubuntu (Vanilla)

Uses the clean pre-install baseline in $BACKUP_DIR for the Vanilla profile,
saves the live customized setup as the Tahoe profile, and diverts the stock
ubuntu.desktop with dpkg-divert so upgrades stay clean.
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

step "Step 6: Install isolated dual Wayland sessions (Tahoe vs Vanilla)"

if [[ ! -f "$BACKUP_DIR/timestamp.txt" ]]; then
  err "Missing baseline backup at $BACKUP_DIR. Run scripts/00-backup.sh first."
  exit 1
fi

PROFILES_DIR="$HOME/.config/ubuntu-desktop-profiles"
SWITCHER_DST="$HOME/.local/bin/ubuntu-profile-switch"
TARGET_USER="${USER:-$(id -un)}"

mkdir -p "$HOME/.local/bin" "$PROFILES_DIR/vanilla/gtk-4.0" "$PROFILES_DIR/tahoe/gtk-4.0"

# 1. Install profile switcher binary
install -m 0755 "$REPO_ROOT/session/ubuntu-profile-switch" "$SWITCHER_DST"
ok "Installed $SWITCHER_DST"

# 2. Populate vanilla profile from clean pre-install backup (only if not yet initialized)
if [[ ! -f "$PROFILES_DIR/vanilla/scalars.json" ]]; then
  python3 - "$BACKUP_DIR/dconf" "$PROFILES_DIR/vanilla" <<'PY'
import configparser
import json
import sys
from pathlib import Path

dconf_dir = Path(sys.argv[1])
out_dir = Path(sys.argv[2])

def parse_ini(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    if not path.exists():
        return values
    cp = configparser.RawConfigParser(interpolation=None)
    cp.optionxform = str
    cp.read_string(path.read_text(encoding="utf-8"))
    for section in cp.sections():
        for k, v in cp.items(section):
            full = f"{section}/{k}" if section != "/" else k
            values[full] = v.strip()
    return values

iface = parse_ini(dconf_dir / "interface.ini")
wm = parse_ini(dconf_dir / "wm-preferences.ini")
mutter = parse_ini(dconf_dir / "mutter.ini")
bg = parse_ini(dconf_dir / "background.ini")
shell = parse_ini(dconf_dir / "shell.ini")
br = parse_ini(dconf_dir / "break-reminders.ini")

scalars = {
    "/org/gnome/desktop/interface/gtk-theme": iface.get("gtk-theme"),
    "/org/gnome/desktop/interface/icon-theme": iface.get("icon-theme"),
    "/org/gnome/desktop/interface/cursor-theme": iface.get("cursor-theme"),
    "/org/gnome/desktop/interface/color-scheme": iface.get("color-scheme"),
    "/org/gnome/desktop/interface/accent-color": iface.get("accent-color"),
    "/org/gnome/desktop/interface/enable-hot-corners": iface.get("enable-hot-corners"),
    "/org/gnome/desktop/wm/preferences/button-layout": wm.get("button-layout"),
    "/org/gnome/mutter/center-new-windows": mutter.get("center-new-windows"),
    "/org/gnome/desktop/background/picture-uri": bg.get("picture-uri"),
    "/org/gnome/desktop/background/picture-uri-dark": bg.get("picture-uri-dark"),
    "/org/gnome/shell/enabled-extensions": shell.get("enabled-extensions"),
    "/org/gnome/shell/disabled-extensions": shell.get("disabled-extensions"),
    "/org/gnome/desktop/break-reminders/movement/fade-screen": br.get("movement/fade-screen"),
    "/org/gnome/desktop/break-reminders/eyesight/fade-screen": br.get("eyesight/fade-screen"),
}
(out_dir / "scalars.json").write_text(
    json.dumps(scalars, indent=2, ensure_ascii=False) + "\n",
    encoding="utf-8",
)

# Extract [extensions/...] sections from shell.ini into extensions.ini
ext_lines = []
in_ext = False
shell_ini = dconf_dir / "shell.ini"
if shell_ini.exists():
    for line in shell_ini.read_text(encoding="utf-8").splitlines():
        if line.startswith("[") and line.endswith("]"):
            sec = line[1:-1]
            if sec == "extensions" or sec.startswith("extensions/"):
                in_ext = True
                rel = sec[len("extensions/"):] if sec.startswith("extensions/") else "/"
                ext_lines.append(f"[{rel}]")
            else:
                in_ext = False
        elif in_ext:
            ext_lines.append(line)
(out_dir / "extensions.ini").write_text("\n".join(ext_lines) + ("\n" if ext_lines else ""), encoding="utf-8")
PY

  if [[ -d "$BACKUP_DIR/gtk-4.0-orig" && ! -L "$BACKUP_DIR/gtk-4.0-orig" ]]; then
    rm -rf "$PROFILES_DIR/vanilla/gtk-4.0"
    cp -a "$BACKUP_DIR/gtk-4.0-orig" "$PROFILES_DIR/vanilla/gtk-4.0"
  fi
  ok "Initialized Vanilla profile from pre-install baseline."
else
  info "Existing Vanilla profile preserved at $PROFILES_DIR/vanilla"
fi

# 3. Capture current live Tahoe setup and wire ~/.config/gtk-4.0 symlink
if [[ -d "$HOME/.config/gtk-4.0" && ! -L "$HOME/.config/gtk-4.0" ]]; then
  rm -rf "$PROFILES_DIR/tahoe/gtk-4.0"
  cp -a "$HOME/.config/gtk-4.0" "$PROFILES_DIR/tahoe/gtk-4.0"
fi
"$SWITCHER_DST" save tahoe
# Convert ~/.config/gtk-4.0 to symlink pointing at tahoe/gtk-4.0
if [[ -d "$HOME/.config/gtk-4.0" && ! -L "$HOME/.config/gtk-4.0" ]]; then
  rm -rf "$HOME/.config/gtk-4.0"
fi
ln -sfn "$PROFILES_DIR/tahoe/gtk-4.0" "$HOME/.config/gtk-4.0"
printf 'tahoe\n' > "$PROFILES_DIR/active"
ok "Saved Tahoe profile and linked ~/.config/gtk-4.0 -> tahoe/gtk-4.0"

# 4. System-level GDM Wayland session entries (uses sudo)
info "Installing Wayland session wrapper and desktop entries (requires sudo) ..."
sudo install -m 0755 -o root -g root "$REPO_ROOT/session/ubuntu-profile-session" /usr/local/bin/ubuntu-profile-session

sudo mkdir -p /usr/share/ubuntu-session-orig
if [[ -e /usr/share/wayland-sessions/ubuntu.desktop ]] \
   && ! dpkg-divert --list /usr/share/wayland-sessions/ubuntu.desktop | grep -q '/usr/share/wayland-sessions/ubuntu.desktop'; then
  sudo dpkg-divert --divert /usr/share/ubuntu-session-orig/ubuntu.desktop --rename /usr/share/wayland-sessions/ubuntu.desktop
fi

sudo tee /usr/share/wayland-sessions/ubuntu-tahoe.desktop >/dev/null <<'EOF'
[Desktop Entry]
Name=Ubuntu (macOS Tahoe)
Comment=Ubuntu GNOME with macOS Tahoe Liquid Glass customization
Exec=/usr/local/bin/ubuntu-profile-session tahoe
TryExec=/usr/local/bin/ubuntu-profile-session
Type=Application
DesktopNames=ubuntu;GNOME
X-GDM-SessionRegisters=true
X-GDM-CanRunHeadless=true
EOF
sudo chmod 0644 /usr/share/wayland-sessions/ubuntu-tahoe.desktop

sudo tee /usr/share/wayland-sessions/ubuntu-vanilla.desktop >/dev/null <<'EOF'
[Desktop Entry]
Name=Ubuntu (Vanilla)
Comment=Ubuntu GNOME with pre-customization default appearance
Exec=/usr/local/bin/ubuntu-profile-session vanilla
TryExec=/usr/local/bin/ubuntu-profile-session
Type=Application
DesktopNames=ubuntu;GNOME
X-GDM-SessionRegisters=true
X-GDM-CanRunHeadless=true
EOF
sudo chmod 0644 /usr/share/wayland-sessions/ubuntu-vanilla.desktop

# 5. Set default AccountsService session for the current user (prefer DBus so accounts-daemon updates in memory)
TARGET_UID="$(id -u "$TARGET_USER")"
if command -v busctl >/dev/null 2>&1 \
   && sudo busctl call org.freedesktop.Accounts \
      "/org/freedesktop/Accounts/User${TARGET_UID}" \
      org.freedesktop.Accounts.User SetSession s "ubuntu-tahoe" >/dev/null 2>&1; then
  ok "Set AccountsService default session via DBus: ubuntu-tahoe"
else
  warn "DBus SetSession unavailable; updating /var/lib/AccountsService/users/$TARGET_USER directly ..."
  sudo python3 - "$TARGET_USER" <<'PY'
import sys
from pathlib import Path

user = sys.argv[1]
p = Path("/var/lib/AccountsService/users") / user
p.parent.mkdir(parents=True, exist_ok=True)
lines = p.read_text(encoding="utf-8").splitlines() if p.exists() else ["[User]"]
if not any(line.strip() == "[User]" for line in lines):
    lines.insert(0, "[User]")

out = []
in_user = False
set_session = False
for line in lines:
    stripped = line.strip()
    if stripped.startswith("[") and stripped.endswith("]"):
        if in_user and not set_session:
            out.append("Session=ubuntu-tahoe")
            set_session = True
        in_user = stripped == "[User]"
        out.append(line)
    elif in_user and stripped.startswith("Session="):
        out.append("Session=ubuntu-tahoe")
        set_session = True
    else:
        out.append(line)

if in_user and not set_session:
    out.append("Session=ubuntu-tahoe")

p.write_text("\n".join(out) + "\n", encoding="utf-8")
PY
  sudo chmod 0644 "/var/lib/AccountsService/users/$TARGET_USER" || true
  sudo systemctl try-reload-or-restart accounts-daemon >/dev/null 2>&1 || true
fi

ok "Dual Wayland sessions installed. Default session for '$TARGET_USER' set to Ubuntu (macOS Tahoe)."
