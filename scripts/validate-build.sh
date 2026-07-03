#!/usr/bin/env bash
# Lightweight validation for CI and local pre-flight checks.
# Does not build an ISO — verifies scripts, config, and debootstrap metadata.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

log() { printf '[validate] %s\n' "$*"; }
die() { printf '[validate] ERROR: %s\n' "$*" >&2; exit 1; }

run_shellcheck() {
  if ! command -v shellcheck >/dev/null 2>&1; then
    log "shellcheck not installed — skipping (install with: apt-get install -y shellcheck)"
    return 0
  fi
  log "Running shellcheck"
  find "${PROJECT_ROOT}" -type f -name '*.sh' ! -path '*/.git/*' -print0 \
    | xargs -0 shellcheck -x
}

syntax_check() {
  log "Bash syntax check (bash -n)"
  local f
  while IFS= read -r -d '' f; do
    bash -n "${f}"
  done < <(find "${PROJECT_ROOT}" -type f -name '*.sh' ! -path '*/.git/*' -print0)
}

check_config() {
  log "Checking required config files"
  local f
  for f in \
    config/version \
    config/chroot/bootstrap.conf \
    config/apt/sources.list \
    config/packages/base.txt \
    config/packages/plasma.txt \
    config/branding/os-release; do
    [[ -f "${PROJECT_ROOT}/${f}" ]] || die "Missing: ${f}"
  done

  # shellcheck source=config/version
  source "${PROJECT_ROOT}/config/version"
  [[ -n "${OPENUBUNTU_VERSION:-}" ]] || die "OPENUBUNTU_VERSION unset in config/version"
  [[ -n "${UBUNTU_SUITE:-}" ]]       || die "UBUNTU_SUITE unset in config/version"
  log "Version: openubuntu ${OPENUBUNTU_VERSION} (${UBUNTU_SUITE})"
}

check_package_lists() {
  log "Checking package manifests are non-empty"
  local f line_count
  for f in config/packages/base.txt config/packages/plasma.txt; do
    line_count="$(grep -cve '^[[:space:]]*#' -e '^[[:space:]]*$' "${PROJECT_ROOT}/${f}" || true)"
    if [[ "${line_count}" -lt 1 ]]; then
      die "Package list appears empty: ${f}"
    fi
  done
}

dry_run_debootstrap() {
  if ! command -v debootstrap >/dev/null 2>&1; then
    log "debootstrap not installed — skipping debootstrap dry-run"
    return 0
  fi

  # shellcheck source=config/version
  source "${PROJECT_ROOT}/config/version"
  local mirror="${UBUNTU_MIRROR:-http://archive.ubuntu.com/ubuntu}"

  log "Debootstrap dry-run (--print-debd) for ${UBUNTU_SUITE}"
  debootstrap \
    --arch=amd64 \
    --variant=minbase \
    --components=main,restricted,universe,multiverse \
    --print-debd \
    "${UBUNTU_SUITE}" \
    /tmp/openubuntu-validate-chroot \
    "${mirror}" \
    >/dev/null
  log "Debootstrap metadata lookup succeeded"
}

main() {
  cd "${PROJECT_ROOT}"
  syntax_check
  run_shellcheck
  check_config
  check_package_lists
  dry_run_debootstrap
  log "Validation passed"
}

main "$@"
