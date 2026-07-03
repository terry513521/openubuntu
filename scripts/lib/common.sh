#!/usr/bin/env bash
# Shared helpers for openubuntu build scripts.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

# shellcheck source=config/version
source "${PROJECT_ROOT}/config/version"
# shellcheck source=config/chroot/bootstrap.conf
source "${PROJECT_ROOT}/config/chroot/bootstrap.conf"

BUILD_DIR="${PROJECT_ROOT}/build"
CHROOT_DIR="${BUILD_DIR}/chroot"
OUTPUT_DIR="${PROJECT_ROOT}/output"
CACHE_DIR="${PROJECT_ROOT}/cache"
ISO_STAGING="${BUILD_DIR}/iso-staging"
SQUASHFS_DIR="${BUILD_DIR}/squashfs"

ISO_NAME="openubuntu-${OPENUBUNTU_VERSION}-${UBUNTU_SUITE}-amd64.iso"

log() {
  printf '[openubuntu] %s\n' "$*"
}

die() {
  printf '[openubuntu] ERROR: %s\n' "$*" >&2
  exit 1
}

require_root() {
  if [[ "${EUID}" -ne 0 ]]; then
    die "This script must be run as root (try: sudo $0)"
  fi
}

require_commands() {
  local cmd
  for cmd in "$@"; do
    command -v "${cmd}" >/dev/null 2>&1 || die "Required command not found: ${cmd}"
  done
}

read_package_list() {
  local list_file="$1"
  [[ -f "${list_file}" ]] || die "Package list not found: ${list_file}"
  grep -v '^[[:space:]]*#' "${list_file}" | grep -v '^[[:space:]]*$' || true
}

mount_chroot() {
  log "Mounting virtual filesystems into chroot"
  mount --bind /dev     "${CHROOT_DIR}/dev"
  mount --bind /dev/pts "${CHROOT_DIR}/dev/pts"
  mount --bind /proc    "${CHROOT_DIR}/proc"
  mount --bind /sys     "${CHROOT_DIR}/sys"
  if [[ -d /run/resolvconf ]]; then
    mount --bind /run/resolvconf/resolv.conf "${CHROOT_DIR}/etc/resolv.conf" 2>/dev/null || \
      cp /etc/resolv.conf "${CHROOT_DIR}/etc/resolv.conf"
  else
    cp /etc/resolv.conf "${CHROOT_DIR}/etc/resolv.conf" 2>/dev/null || true
  fi
}

umount_chroot() {
  log "Unmounting chroot filesystems"
  umount -lf "${CHROOT_DIR}/dev/pts" 2>/dev/null || true
  umount -lf "${CHROOT_DIR}/dev"     2>/dev/null || true
  umount -lf "${CHROOT_DIR}/proc"    2>/dev/null || true
  umount -lf "${CHROOT_DIR}/sys"     2>/dev/null || true
  umount -lf "${CHROOT_DIR}/etc/resolv.conf" 2>/dev/null || true
}

chroot_run() {
  chroot "${CHROOT_DIR}" /bin/bash -c "$*"
}

ensure_build_dirs() {
  mkdir -p "${BUILD_DIR}" "${OUTPUT_DIR}" "${CACHE_DIR}"
}
