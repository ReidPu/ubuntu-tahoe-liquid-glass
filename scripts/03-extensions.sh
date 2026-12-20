#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

EXTRAS_MODE="all"

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Installs GNOME Shell extensions:
  Core (always installed):
    - $LG_UUID (pinned @ ${LIQUID_GLASS_SHA:0:10})
    - $DHRUVA_UUID (pinned @ ${DHRUVA_SHA:0:10})
    - $FTO_UUID (bundled self-contained copy)
    - $BMS_UUID (from extensions.gnome.org, Overview + AppFolder only)

  Options:
    --core-only             Skip optional extensions (same as --extras none)
    --with-curated-extras   Install compiz-windows-effect + Vitals
    --with-all-extras       Install curated + tilingshell, CoverflowAltTab,
                            tasks-in-panel, add-to-desktop, gnome-ui-tune (default)
    --extras <mode>         One of: all | curated | none
    --force                 Bypass OS/GNOME preflight check
    -h, --help              Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --core-only) EXTRAS_MODE="none" ;;
    --with-curated-extras) EXTRAS_MODE="curated" ;;
    --with-all-extras) EXTRAS_MODE="all" ;;
    --extras)
      shift
      [[ $# -gt 0 ]] || { err "--extras requires a value (all|curated|none)"; exit 2; }
      EXTRAS_MODE="$1"
      ;;
    --force) FORCE_INSTALL=1 ;;
    -h|--help) usage; exit 0 ;;
    *) err "Unknown option: $1"; usage; exit 2 ;;
  esac
  shift
done

case "$EXTRAS_MODE" in
  all|curated|none) ;;
  *) err "Invalid --extras mode: $EXTRAS_MODE (expected all|curated|none)"; exit 2 ;;
esac

install_ego_extension() {
  local uuid="$1"
  local required="${2:-0}"
  local gs_major="50"
  if command -v gnome-shell >/dev/null 2>&1; then
    gs_major="$(gnome-shell --version 2>/dev/null | grep -oE '[0-9]+' | head -n1 || echo 50)"
  fi

  info "Fetching $uuid from extensions.gnome.org (GNOME Shell $gs_major) ..."
  local tmp_zip
  tmp_zip="$(mktemp --suffix=.zip)"

  if python3 - "$uuid" "$gs_major" "$tmp_zip" <<'PY'
import json
import sys
import urllib.parse
import urllib.request

uuid, gs_ver, out_path = sys.argv[1], sys.argv[2], sys.argv[3]
headers = {"User-Agent": "ubuntu-tahoe-liquid-glass/1.0"}

def fetch_json(url):
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=25) as resp:
        return json.loads(resp.read().decode("utf-8"))

info_url = (
    "https://extensions.gnome.org/extension-info/?"
    + urllib.parse.urlencode({"uuid": uuid, "shell_version": gs_ver})
)
try:
    data = fetch_json(info_url)
except Exception:
    fallback_url = (
        "https://extensions.gnome.org/extension-info/?"
        + urllib.parse.urlencode({"uuid": uuid})
    )
    data = fetch_json(fallback_url)

dl = data.get("download_url")
if not dl:
    raise SystemExit(f"No download_url returned for {uuid}")
dl_url = "https://extensions.gnome.org" + dl if dl.startswith("/") else dl
req = urllib.request.Request(dl_url, headers=headers)
with urllib.request.urlopen(req, timeout=60) as resp, open(out_path, "wb") as f:
    f.write(resp.read())
PY
  then
    if gnome-extensions install --force "$tmp_zip"; then
      rm -f "$tmp_zip"
      record_installed_extension "$uuid"
      ok "Installed EGO extension: $uuid"
      return 0
    fi
  fi

  rm -f "$tmp_zip"
  if [[ "$required" -eq 1 ]]; then
    err "Failed to install required extension: $uuid"
    exit 1
  fi
  warn "Skipped optional extension (download/install failed): $uuid"
  return 0
}

require_non_root
preflight_check

step "Step 3: Install GNOME Shell extensions (extras=$EXTRAS_MODE)"

REPOS_DIR="$CACHE_DIR/repos"
mkdir -p "$REPOS_DIR" "$EXT_DIR"

# 1. Pinned liquid-glass
clone_pinned "$LIQUID_GLASS_REPO" "$LIQUID_GLASS_SHA" "$REPOS_DIR/liquid-glass"
if [[ ! -d "$REPOS_DIR/liquid-glass/$LG_UUID" ]]; then
  err "Missing expected directory $REPOS_DIR/liquid-glass/$LG_UUID"
  exit 1
fi
rm -rf "$EXT_DIR/$LG_UUID"
cp -a "$REPOS_DIR/liquid-glass/$LG_UUID" "$EXT_DIR/$LG_UUID"
if [[ -d "$EXT_DIR/$LG_UUID/schemas" ]]; then
  glib-compile-schemas "$EXT_DIR/$LG_UUID/schemas"
fi
record_installed_extension "$LG_UUID"
ok "Installed $LG_UUID @ ${LIQUID_GLASS_SHA:0:10}"

# 2. Pinned dhruva
clone_pinned "$DHRUVA_REPO" "$DHRUVA_SHA" "$REPOS_DIR/dhruva"
for req in extension.js metadata.json schemas; do
  if [[ ! -e "$REPOS_DIR/dhruva/$req" ]]; then
    err "Missing required dhruva item: $REPOS_DIR/dhruva/$req"
    exit 1
  fi
done
rm -rf "$EXT_DIR/$DHRUVA_UUID"
mkdir -p "$EXT_DIR/$DHRUVA_UUID"
for item in extension.js prefs.js metadata.json stylesheet.css src icons media schemas po; do
  if [[ -e "$REPOS_DIR/dhruva/$item" ]]; then
    cp -a "$REPOS_DIR/dhruva/$item" "$EXT_DIR/$DHRUVA_UUID/$item"
  fi
done
glib-compile-schemas "$EXT_DIR/$DHRUVA_UUID/schemas"
record_installed_extension "$DHRUVA_UUID"
ok "Installed $DHRUVA_UUID @ ${DHRUVA_SHA:0:10}"

# 3. Bundled focus-tiling-opacity@local (self-contained copy, safe if repo is deleted)
rm -rf "$EXT_DIR/$FTO_UUID"
cp -a "$REPO_ROOT/extensions/$FTO_UUID" "$EXT_DIR/$FTO_UUID"
record_installed_extension "$FTO_UUID"
ok "Installed $FTO_UUID"

# 4. Core EGO extension: blur-my-shell (configured Overview + AppFolder only in step 4)
install_ego_extension "$BMS_UUID" 0

# 5. Optional EGO extensions
if [[ "$EXTRAS_MODE" == "curated" || "$EXTRAS_MODE" == "all" ]]; then
  for uuid in "${CURATED_EXTS[@]}"; do
    install_ego_extension "$uuid" 0
  done
fi
if [[ "$EXTRAS_MODE" == "all" ]]; then
  for uuid in "${FULL_EXTRA_EXTS[@]}"; do
    install_ego_extension "$uuid" 0
  done
fi

ok "Extension installation complete."
