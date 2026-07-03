#!/usr/bin/env bash
# Phase 4: Apply openubuntu branding — os-release, motd, KDE defaults, installer stubs.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

require_root
[[ -d "${CHROOT_DIR}" ]] || die "Chroot not found."

BRANDING="${PROJECT_ROOT}/config/branding"

log "Installing /etc/os-release"
cp "${BRANDING}/os-release" "${CHROOT_DIR}/etc/os-release"
ln -sf /etc/os-release "${CHROOT_DIR}/usr/lib/os-release"

log "Installing motd"
mkdir -p "${CHROOT_DIR}/etc/update-motd.d"
install -m 0755 /dev/stdin "${CHROOT_DIR}/etc/update-motd.d/99-openubuntu" <<'EOF'
#!/bin/sh
cat /etc/openubuntu-motd 2>/dev/null || true
EOF
cp "${BRANDING}/motd" "${CHROOT_DIR}/etc/openubuntu-motd"

log "Configuring SDDM as default display manager"
echo "/usr/bin/sddm" > "${CHROOT_DIR}/etc/X11/default-display-manager"

mount_chroot
trap umount_chroot EXIT

chroot_run "DEBIAN_FRONTEND=noninteractive dpkg-reconfigure sddm || true"

# KDE / Plasma minimal defaults for new users (live + installed)
SKEL="${CHROOT_DIR}/etc/skel/.config"
mkdir -p "${SKEL}"

cat > "${SKEL}/kdeglobals" <<'EOF'
[General]
ColorScheme=BreezeLight

[KDE]
widgetStyle=Breeze
EOF

cat > "${SKEL}/plasma-org.kde.plasma.desktop-appletsrc" <<'EOF'
[Containments][1]
activityId=
formfactor=0
immutability=1
lastScreen=0
location=0
plugin=org.kde.panel
wallpaperplugin=org.kde.image

[Containments][1][General]
AppletOrder=1;2;3
ToolBoxButtonState=topcenter

[Containments][2]
activityId=
formfactor=2
immutability=1
lastScreen=0
location=4
plugin=org.kde.desktopcontainment
wallpaperplugin=org.kde.image
EOF

# Optional wallpaper — enable when config/branding/wallpaper.png exists
if [[ -f "${BRANDING}/wallpaper.png" ]]; then
  log "Installing custom wallpaper"
  mkdir -p "${CHROOT_DIR}/usr/share/wallpapers/openubuntu"
  cp "${BRANDING}/wallpaper.png" "${CHROOT_DIR}/usr/share/wallpapers/openubuntu/wallpaper.png"
fi

# Calamares stub (documentation only unless package installed)
if [[ -d "${PROJECT_ROOT}/config/calamares" ]] && \
   chroot_run "dpkg -l calamares >/dev/null 2>&1"; then
  log "Copying Calamares configuration stub"
  mkdir -p "${CHROOT_DIR}/etc/calamares"
  cp -r "${PROJECT_ROOT}/config/calamares/." "${CHROOT_DIR}/etc/calamares/"
fi

log "Branding applied"
