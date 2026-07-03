#!/usr/bin/env bash
# Phase 1: Create minimal Ubuntu base system with debootstrap.
#
# debootstrap unpacks a minimal root filesystem from Ubuntu repositories
# without running the full installer. We use the package list in
# config/packages/base.txt for the initial seed set.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

require_root
require_commands debootstrap
ensure_build_dirs

if [[ -d "${CHROOT_DIR}" && "${FORCE_DEBOOTSTRAP:-0}" != "1" ]]; then
  log "Chroot already exists at ${CHROOT_DIR}; set FORCE_DEBOOTSTRAP=1 to recreate"
  exit 0
fi

log "Removing existing chroot (if any)"
rm -rf "${CHROOT_DIR}"
mkdir -p "${CHROOT_DIR}"

log "Running debootstrap for ${UBUNTU_SUITE} (this may take several minutes)"
# minbase only — full package set is installed in 03-install-packages.sh
debootstrap \
  --arch=amd64 \
  --variant=minbase \
  --components=main,restricted,universe,multiverse \
  "${UBUNTU_SUITE}" \
  "${CHROOT_DIR}" \
  "${UBUNTU_MIRROR}"

log "Copying APT sources"
mkdir -p "${CHROOT_DIR}/etc/apt"
cp "${PROJECT_ROOT}/config/apt/sources.list" "${CHROOT_DIR}/etc/apt/sources.list"

log "Debootstrap complete"
