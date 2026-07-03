#!/usr/bin/env bash
# openubuntu WSL2 / Linux build helper.
#
# Run from inside WSL2 (Ubuntu 22.04 or 24.04):
#   cd /mnt/c/Users/com/openubuntu   # or ~/openubuntu (faster)
#   chmod +x wsl-build.sh build.sh scripts/*.sh
#   ./wsl-build.sh
#
# From Windows PowerShell (delegates to WSL):
#   wsl -d Ubuntu-24.04 -- bash /mnt/c/Users/com/openubuntu/wsl-build.sh
#
# Passes through arguments to build.sh (e.g. --clean, --help).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="${SCRIPT_DIR}"

readonly BUILD_PACKAGES=(
  debootstrap
  squashfs-tools
  xorriso
  grub-efi-amd64-bin
  grub-pc-bin
  grub-common
  rsync
)

log()  { printf '[wsl-build] %s\n' "$*"; }
warn() { printf '[wsl-build] WARNING: %s\n' "$*" >&2; }
die()  { printf '[wsl-build] ERROR: %s\n' "$*" >&2; exit 1; }

is_wsl() {
  grep -qiE '(microsoft|wsl)' /proc/version 2>/dev/null \
    || [[ -n "${WSL_DISTRO_NAME:-}" ]] \
    || [[ -n "${WSL_INTEROP:-}" ]]
}

detect_env() {
  local uname_s
  uname_s="$(uname -s 2>/dev/null || echo unknown)"
  if is_wsl; then
    echo wsl
  elif [[ "${uname_s}" == "Linux" ]]; then
    echo linux
  else
    echo other
  fi
}

check_ubuntu_version() {
  if [[ ! -f /etc/os-release ]]; then
    warn "Cannot read /etc/os-release — expected Ubuntu 22.04 or 24.04"
    return 0
  fi
  # shellcheck source=/dev/null
  source /etc/os-release
  case "${VERSION_ID:-}" in
    22.04|24.04) log "Build host: ${PRETTY_NAME:-Ubuntu}" ;;
    *)
      warn "Untested Ubuntu/Debian version: ${PRETTY_NAME:-unknown}"
      warn "openubuntu is tested on Ubuntu 22.04 and 24.04 only."
      ;;
  esac
}

warn_windows_mount() {
  case "${PROJECT_ROOT}" in
    /mnt/*)
      warn "Project is on a Windows drive (${PROJECT_ROOT})."
      warn "Builds work but are slower than a native Linux path (e.g. ~/openubuntu)."
      warn "For large ISO output, ensure enough free space on that drive (~20 GB)."
      ;;
  esac
}

wsl_preflight() {
  if [[ ! -e /dev/fuse ]] && ! grep -q fuse /proc/filesystems 2>/dev/null; then
    warn "FUSE may be unavailable — squashfs/loop steps can fail in some WSL setups."
  fi
  if ! sudo -n true 2>/dev/null; then
    log "sudo will prompt for your password during dependency install and build."
  fi
}

missing_packages() {
  local pkg missing=()
  for pkg in "${BUILD_PACKAGES[@]}"; do
    if ! dpkg-query -W -f='${Status}' "${pkg}" 2>/dev/null | grep -q 'install ok installed'; then
      missing+=("${pkg}")
    fi
  done
  if ((${#missing[@]})); then
    printf '%s\n' "${missing[@]}"
  fi
}

install_build_deps() {
  local missing
  missing="$(missing_packages || true)"
  if [[ -z "${missing}" ]]; then
    log "All build dependencies are installed."
    return 0
  fi

  log "Missing packages:"
  while IFS= read -r pkg; do
    [[ -n "${pkg}" ]] && printf '  - %s\n' "${pkg}"
  done <<< "${missing}"
  echo
  if [[ -t 0 ]]; then
    read -r -p "Install with apt-get now? [Y/n] " reply
    case "${reply}" in
      [Nn]*) die "Install dependencies manually: sudo apt-get install -y ${BUILD_PACKAGES[*]}" ;;
    esac
  else
    log "Non-interactive shell — installing dependencies automatically."
  fi

  sudo apt-get update
  # shellcheck disable=SC2086
  sudo apt-get install -y ${BUILD_PACKAGES[*]}
  log "Dependencies installed."
}

ensure_executable() {
  chmod +x "${PROJECT_ROOT}/build.sh" "${PROJECT_ROOT}/wsl-build.sh" \
    "${PROJECT_ROOT}"/scripts/*.sh 2>/dev/null || true
}

print_windows_paths() {
  cat <<EOF

Windows path reference (adjust username if needed):
  Windows:  C:\\Users\\com\\openubuntu
  WSL:      /mnt/c/Users/com/openubuntu

Clone or copy the repo into WSL, then:
  cd /mnt/c/Users/com/openubuntu
  ./wsl-build.sh

From PowerShell without entering WSL:
  wsl -d Ubuntu-24.04 -- bash /mnt/c/Users/com/openubuntu/wsl-build.sh

See docs/WINDOWS.md for WSL2 setup and QEMU testing.

EOF
}

usage_other_platform() {
  cat >&2 <<EOF
This helper must run inside WSL2 or native Linux.

$(print_windows_paths)
EOF
  exit 1
}

main() {
  local env
  env="$(detect_env)"

  case "${env}" in
    other) usage_other_platform ;;
    wsl)
      log "Detected WSL2."
      warn_windows_mount
      wsl_preflight
      ;;
    linux)
      log "Detected native Linux (not WSL)."
      ;;
  esac

  check_ubuntu_version
  ensure_executable
  install_build_deps

  log "Starting openubuntu build via build.sh"
  exec sudo "${PROJECT_ROOT}/build.sh" "$@"
}

main "$@"
