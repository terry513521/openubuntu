#!/usr/bin/env bash
# Phase 5: Build squashfs root filesystem and create bootable UEFI ISO with xorriso.
#
# Pipeline:
#   1. Copy kernel/initrd from chroot
#   2. mksquashfs chroot -> filesystem.squashfs
#   3. Stage EFI boot loader (grub)
#   4. xorriso -> output ISO

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

require_root
require_commands mksquashfs xorriso grub-mkimage
[[ -d "${CHROOT_DIR}" ]] || die "Chroot not found."

ensure_build_dirs
rm -rf "${ISO_STAGING}" "${SQUASHFS_DIR}"
mkdir -p "${ISO_STAGING}/casper" "${ISO_STAGING}/boot/grub" "${SQUASHFS_DIR}"

log "Generating initramfs with casper live hooks"
mount_chroot
trap umount_chroot EXIT

KERNEL_VERSION="$(chroot_run 'ls -1 /lib/modules | sort -V | tail -1' | tr -d '\r')"
[[ -n "${KERNEL_VERSION}" ]] || die "No kernel modules found in chroot"

chroot_run "update-initramfs -c -k ${KERNEL_VERSION}"

log "Copying kernel and initrd to ISO staging"
cp "${CHROOT_DIR}/boot/vmlinuz-${KERNEL_VERSION}" "${ISO_STAGING}/casper/vmlinuz"
cp "${CHROOT_DIR}/boot/initrd.img-${KERNEL_VERSION}" "${ISO_STAGING}/casper/initrd"

umount_chroot
trap - EXIT

log "Creating squashfs (compressed root filesystem)"
mksquashfs "${CHROOT_DIR}" "${ISO_STAGING}/casper/filesystem.squashfs" \
  -comp zstd -Xcompression-level 15 -noappend \
  -e boot -e dev -e proc -e sys -e tmp -e run -e mnt -e media

du -sx --block-size=1 "${CHROOT_DIR}" | cut -f1 > "${ISO_STAGING}/casper/filesystem.size"

log "Writing manifest"
cat > "${ISO_STAGING}/casper/filesystem.manifest" <<EOF
openubuntu ${OPENUBUNTU_VERSION}
ubuntu-base ${UBUNTU_SUITE}
EOF

log "Configuring GRUB for live boot"
cat > "${ISO_STAGING}/boot/grub/grub.cfg" <<EOF
set default=0
set timeout=10

menuentry "openubuntu ${OPENUBUNTU_VERSION} (live)" {
    linux /casper/vmlinuz boot=casper quiet splash ---
    initrd /casper/initrd
}

menuentry "openubuntu ${OPENUBUNTU_VERSION} (safe graphics)" {
    linux /casper/vmlinuz boot=casper nomodeset ---
    initrd /casper/initrd
}
EOF

log "Building EFI boot image"
GRUB_STANDALONE="${BUILD_DIR}/grub-standalone.efi"
grub-mkstandalone \
  --format=x86_64-efi \
  --output="${GRUB_STANDALONE}" \
  --modules="part_gpt part_msdos fat iso9660 squash4" \
  --locales="" \
  --fonts="" \
  "boot/grub/grub.cfg=${ISO_STAGING}/boot/grub/grub.cfg"

mkdir -p "${ISO_STAGING}/EFI/BOOT"
cp "${GRUB_STANDALONE}" "${ISO_STAGING}/EFI/BOOT/BOOTX64.EFI"

ISO_OUTPUT="${OUTPUT_DIR}/${ISO_NAME}"
log "Creating ISO: ${ISO_OUTPUT}"

xorriso -as mkisofs \
  -iso-level 3 \
  -full-iso9660-filenames \
  -volid "OPENUBUNTU_${OPENUBUNTU_VERSION}" \
  -eltorito-alt-boot \
  -e EFI/BOOT/BOOTX64.EFI \
  -no-emul-boot \
  -isohybrid-gpt-basdat \
  -output "${ISO_OUTPUT}" \
  "${ISO_STAGING}"

log "ISO build complete: ${ISO_OUTPUT}"
ls -lh "${ISO_OUTPUT}"
