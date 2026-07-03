#!/usr/bin/env bash
# Phase 3: Install KDE Plasma and remaining packages inside the chroot.
#
# Uses curated manifests in config/packages/. Keeps the image lean by
# disabling recommends/suggests (configured in 02-chroot-setup.sh).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

require_root
[[ -d "${CHROOT_DIR}" ]] || die "Chroot not found. Run earlier phases first."

mount_chroot
trap umount_chroot EXIT

log "Updating package indices"
export DEBIAN_FRONTEND=noninteractive
chroot_run "apt-get update"

PLASMA_PACKAGES="$(read_package_list "${PROJECT_ROOT}/config/packages/plasma.txt")"
BASE_PACKAGES="$(read_package_list "${PROJECT_ROOT}/config/packages/base.txt")"

# Merge lists, deduplicate
ALL_PACKAGES="$(printf '%s\n%s\n' "${BASE_PACKAGES}" "${PLASMA_PACKAGES}" | sort -u)"

if [[ "${INSTALL_OPTIONAL:-0}" == "1" ]]; then
  OPTIONAL_PACKAGES="$(read_package_list "${PROJECT_ROOT}/config/packages/optional.txt")"
  ALL_PACKAGES="$(printf '%s\n%s\n' "${ALL_PACKAGES}" "${OPTIONAL_PACKAGES}" | sort -u)"
  log "Including optional packages"
fi

log "Installing packages (this is the longest step)"
PKG_LIST="${CHROOT_DIR}/tmp/openubuntu-packages.list"
mkdir -p "${CHROOT_DIR}/tmp"
echo "${ALL_PACKAGES}" > "${PKG_LIST}"
chroot_run "DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \$(tr '\n' ' ' < /tmp/openubuntu-packages.list)"

log "Installing casper initramfs hook for live boot"
chroot_run "apt-get install -y --no-install-recommends casper"

log "Cleaning APT cache to shrink image"
chroot_run "apt-get clean"
chroot_run "rm -rf /var/lib/apt/lists/*"

log "Package installation complete"
