#!/usr/bin/env bash
# openubuntu ISO build orchestrator — single entry point for all phases.
#
# Usage:
#   sudo ./build.sh              # full build
#   sudo ./build.sh --clean      # remove build artifacts
#   sudo INSTALL_OPTIONAL=1 ./build.sh   # include optional packages
#
# Must be run on Ubuntu 22.04/24.04 (or Debian with debootstrap).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="${SCRIPT_DIR}"

# shellcheck source=scripts/lib/common.sh
source "${PROJECT_ROOT}/scripts/lib/common.sh"

usage() {
  cat <<EOF
openubuntu ISO builder

Usage: sudo $0 [OPTIONS]

Options:
  --clean       Remove build/, output/, and cache/ directories
  --help        Show this help

Environment:
  INSTALL_OPTIONAL=1    Install packages from config/packages/optional.txt
  FORCE_DEBOOTSTRAP=1 Recreate chroot from scratch
  UBUNTU_MIRROR=...   Override Ubuntu mirror URL

Prerequisites (Ubuntu 24.04 build host):
  debootstrap squashfs-tools xorriso grub-efi-amd64-bin grub-pc-bin

EOF
}

clean_build() {
  log "Cleaning build artifacts"
  rm -rf "${BUILD_DIR}" "${OUTPUT_DIR}" "${CACHE_DIR}"
  log "Clean complete"
}

build_iso() {
  require_root
  require_commands debootstrap mksquashfs xorriso grub-mkimage

  log "=== openubuntu ${OPENUBUNTU_VERSION} (${UBUNTU_SUITE}) ==="
  log "Project root: ${PROJECT_ROOT}"

  bash "${PROJECT_ROOT}/scripts/01-debootstrap.sh"
  bash "${PROJECT_ROOT}/scripts/02-chroot-setup.sh"
  bash "${PROJECT_ROOT}/scripts/03-install-packages.sh"
  bash "${PROJECT_ROOT}/scripts/04-apply-branding.sh"
  bash "${PROJECT_ROOT}/scripts/05-create-iso.sh"

  log "=== Build finished successfully ==="
  log "ISO: ${OUTPUT_DIR}/${ISO_NAME}"
}

main() {
  case "${1:-}" in
    --clean)
      clean_build
      ;;
    --help|-h)
      usage
      ;;
    "")
      build_iso
      ;;
    *)
      die "Unknown option: $1 (try --help)"
      ;;
  esac
}

main "$@"
