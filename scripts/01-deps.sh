#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"

DRY_RUN=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [--dry-run] [--force] [--help]

Installs required APT dependencies for building and running the macOS Tahoe +
Liquid Glass desktop customization on Ubuntu 26.04 (GNOME 50).
EOF
}

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --force) FORCE_INSTALL=1 ;;
    -h|--help) usage; exit 0 ;;
    *) err "Unknown option: $arg"; usage; exit 2 ;;
  esac
done

PACKAGES=(
  git
  curl
  python3
  dconf-cli
  libglib2.0-bin
  libglib2.0-dev-bin
  libxml2-utils
  sassc
  imagemagick
  unzip
  gnome-shell-extensions
  gnome-tweaks
)

require_non_root

step "Step 1: Install APT dependencies"
info "Packages: ${PACKAGES[*]}"

if [[ "$DRY_RUN" -eq 1 ]]; then
  info "Dry-run mode: skipping apt-get install."
  exit 0
fi

sudo apt-get update
DEBIAN_FRONTEND=noninteractive sudo apt-get install -y "${PACKAGES[@]}"

ok "Dependencies installed."
