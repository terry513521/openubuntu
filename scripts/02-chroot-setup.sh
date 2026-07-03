#!/usr/bin/env bash
# Phase 2: Configure the chroot — locale, timezone, hostname, live-boot hooks.
#
# Runs inside the mounted chroot after debootstrap. Sets up casper for
# live-session behavior and prepares the system for package installation.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

require_root
[[ -d "${CHROOT_DIR}" ]] || die "Chroot not found. Run 01-debootstrap.sh first."

mount_chroot
trap umount_chroot EXIT

log "Configuring locale (${DEFAULT_LOCALE})"
chroot_run "echo '${DEFAULT_LOCALE} UTF-8' >> /etc/locale.gen"
chroot_run "locale-gen"
chroot_run "update-locale LANG=${DEFAULT_LOCALE}"

log "Setting timezone (${DEFAULT_TIMEZONE})"
chroot_run "ln -sf /usr/share/zoneinfo/${DEFAULT_TIMEZONE} /etc/localtime"
chroot_run "dpkg-reconfigure -f noninteractive tzdata"

log "Setting hostname"
cp "${PROJECT_ROOT}/config/branding/hostname" "${CHROOT_DIR}/etc/hostname"
echo "127.0.1.1 openubuntu" >> "${CHROOT_DIR}/etc/hosts"

log "Configuring APT for noninteractive installs"
cat > "${CHROOT_DIR}/etc/apt/apt.conf.d/90openubuntu" <<'EOF'
APT::Install-Recommends "false";
APT::Install-Suggests "false";
Dpkg::Options {
   "--force-confdef";
   "--force-confold";
};
EOF

log "Enabling NetworkManager"
chroot_run "systemctl enable NetworkManager.service || true"

log "Configuring casper live user (${LIVE_USERNAME})"
mkdir -p "${CHROOT_DIR}/etc/casper.conf.d"
cat > "${CHROOT_DIR}/etc/casper.conf" <<EOF
export USERNAME="${LIVE_USERNAME}"
export USERFULLNAME="openubuntu Live"
export HOME="/home/\${USERNAME}"
export HOST="${LIVE_USERNAME}"
export BUILD_SYSTEM="openubuntu"
EOF

log "Creating live user skeleton"
chroot_run "useradd -m -s /bin/bash -G adm,cdrom,sudo,audio,video,plugdev,netdev ${LIVE_USERNAME} || true"
echo "${LIVE_USERNAME} ALL=(ALL) NOPASSWD:ALL" > "${CHROOT_DIR}/etc/sudoers.d/${LIVE_USERNAME}"
chmod 0440 "${CHROOT_DIR}/etc/sudoers.d/${LIVE_USERNAME}"

if [[ "${LOCK_ROOT}" == "true" ]]; then
  chroot_run "passwd -l root"
fi

log "Chroot setup complete"
