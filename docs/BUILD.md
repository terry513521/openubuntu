# Building openubuntu

This guide covers end-to-end ISO creation, customization, testing, and troubleshooting.

## Overview

The build pipeline uses **debootstrap** (not live-build) for transparency and control:

```mermaid
flowchart LR
  A[01 debootstrap] --> B[02 chroot setup]
  B --> C[03 install packages]
  C --> D[04 branding]
  D --> E[05 squashfs + xorriso]
  E --> F[output/*.iso]
```

Each phase is a standalone script in `scripts/`; `build.sh` runs them in order.

## Build host requirements

| Requirement | Details |
|-------------|---------|
| OS | Ubuntu 24.04 LTS (recommended) or 22.04 LTS |
| Architecture | amd64 (scripts assume x86_64) |
| Privileges | root (`sudo`) for debootstrap, mount, mksquashfs |
| Disk | ~20 GB free (chroot + squashfs + ISO) |
| RAM | 4 GB minimum, 8 GB recommended |
| Network | Reliable connection to Ubuntu mirrors |

### Install dependencies

```bash
make deps
```

Equivalent manual install:

```bash
sudo apt-get update
sudo apt-get install -y \
  debootstrap \
  squashfs-tools \
  xorriso \
  grub-efi-amd64-bin \
  grub-pc-bin \
  grub-common \
  rsync
```

## Standard build

```bash
cd openubuntu
sudo ./build.sh
```

Expected runtime: **30–90 minutes** depending on mirror speed and CPU (package download + squashfs compression dominate).

Output:

```
output/openubuntu-0.1.0-noble-amd64.iso
```

### Build with optional packages

```bash
sudo INSTALL_OPTIONAL=1 ./build.sh
```

Installs entries from `config/packages/optional.txt` (Firefox, firmware, Calamares).

### Force rebuild from scratch

```bash
sudo ./build.sh --clean
sudo FORCE_DEBOOTSTRAP=1 ./build.sh
```

### Custom mirror

```bash
sudo UBUNTU_MIRROR=http://mirror.example.com/ubuntu ./build.sh
```

Edit `config/apt/sources.list` if the chroot should keep using that mirror.

## Phase details

### Phase 1 — debootstrap (`01-debootstrap.sh`)

Creates `build/chroot/` with Ubuntu `minbase`. Copies APT sources from `config/apt/sources.list`.

### Phase 2 — chroot setup (`02-chroot-setup.sh`)

- Generates locale (`en_US.UTF-8` by default)
- Sets timezone, hostname
- Configures casper for live boot (`/etc/casper.conf`)
- Creates live user `openubuntu` with passwordless sudo
- Locks root password

Override defaults in `config/chroot/bootstrap.conf`.

### Phase 3 — packages (`03-install-packages.sh`)

Installs manifests:

- `config/packages/base.txt`
- `config/packages/plasma.txt`
- optionally `config/packages/optional.txt`

APT recommends/suggests are disabled to keep the image lean.

### Phase 4 — branding (`04-apply-branding.sh`)

- `/etc/os-release` from `config/branding/os-release`
- MOTD, SDDM default, KDE skel settings
- Optional wallpaper: add `config/branding/wallpaper.png`

Update version in **both** `config/version` and `config/branding/os-release`.

### Phase 5 — ISO (`05-create-iso.sh`)

1. `update-initramfs` with casper hooks
2. `mksquashfs` → `casper/filesystem.squashfs` (zstd compression)
3. GRUB EFI standalone → `EFI/BOOT/BOOTX64.EFI`
4. `xorriso` → final ISO

## Testing with QEMU

After a successful build:

```bash
make test-qemu
```

Manual QEMU (UEFI + KVM):

```bash
ISO=output/openubuntu-0.1.0-noble-amd64.iso

qemu-system-x86_64 \
  -m 4096 \
  -smp 2 \
  -enable-kvm \
  -cdrom "$ISO" \
  -boot d \
  -vga virtio
```

For UEFI firmware ( closer to modern hardware ):

```bash
sudo apt-get install ovmf

qemu-system-x86_64 \
  -m 4096 -smp 2 -enable-kvm \
  -bios /usr/share/ovmf/OVMF.fd \
  -cdrom "$ISO" \
  -boot d
```

### VirtualBox / VMware

Create a new VM (64-bit Linux, 4 GB RAM, EFI optional), attach the ISO as optical drive, boot.

### USB boot

```bash
sudo dd if=output/openubuntu-*.iso of=/dev/sdX bs=4M status=progress conv=fsync
```

Replace `/dev/sdX` with your USB device. **Double-check the device name** — wrong target will destroy data.

## Customization

### Change openubuntu version

1. Edit `config/version` (`OPENUBUNTU_VERSION`, `OPENUBUNTU_CODENAME`)
2. Edit `config/branding/os-release` to match
3. Rebuild

### Add/remove packages

Edit the appropriate file under `config/packages/`. Add a comment explaining non-obvious choices.

Rebuild from phase 3 if chroot already exists:

```bash
sudo ./scripts/03-install-packages.sh
sudo ./scripts/04-apply-branding.sh
sudo ./scripts/05-create-iso.sh
```

### Switch browser

Default: none (minimal). For Firefox:

```bash
sudo INSTALL_OPTIONAL=1 ./build.sh
```

For Chromium instead, edit `config/packages/optional.txt` and swap `firefox` for `chromium-browser` (or `chromium` depending on noble package name).

### Calamares installer

1. Add `calamares` to optional install (or base list)
2. Develop full config under `config/calamares/` (see upstream docs)
3. `04-apply-branding.sh` copies config when calamares is installed

## Troubleshooting

### `debootstrap: command not found`

Run `make deps` on the build host.

### `This script must be run as root`

All build scripts require root for debootstrap and mount operations:

```bash
sudo ./build.sh
```

### Debootstrap fails / mirror errors

- Check network and DNS
- Try a different `UBUNTU_MIRROR`
- Ensure suite in `config/version` (`noble`) matches `config/apt/sources.list`

### `E: Unable to locate package ...`

Package names change between Ubuntu releases. Verify on a noble system:

```bash
apt-cache search <package>
```

Update `config/packages/*.txt` accordingly. Common Plasma package renames are documented in Ubuntu release notes.

### Chroot mount failures (`/dev busy`)

```bash
sudo ./build.sh --clean
# or manually:
sudo umount -lf build/chroot/dev/pts
sudo umount -lf build/chroot/dev
sudo umount -lf build/chroot/proc
sudo umount -lf build/chroot/sys
```

### Squashfs / ISO boot shows black screen

- Try **safe graphics** entry in GRUB (`nomodeset`)
- Add `INSTALL_OPTIONAL=1` to include `linux-firmware`
- Test in QEMU with `-vga std` instead of virtio

### Build on WSL2

WSL2 can work with systemd and privileged operations but is **not officially supported**. Prefer native Ubuntu or a VM. Issues include FUSE, loop devices, and mount semantics.

### Windows

ISO builds **cannot** run on Windows. Clone the repo inside Ubuntu (VM, dual-boot, or cloud CI).

## CI suggestion

Example GitHub Actions pattern:

```yaml
# .github/workflows/build-iso.yml (not included — add if needed)
runs-on: ubuntu-24.04
steps:
  - uses: actions/checkout@v4
  - run: sudo apt-get install -y debootstrap squashfs-tools xorriso grub-efi-amd64-bin grub-pc-bin
  - run: sudo ./build.sh
  - uses: actions/upload-artifact@v4
    with:
      name: openubuntu-iso
      path: output/*.iso
```

Full ISO artifacts are large; consider scheduled releases only.

## Getting help

Open an issue at the project repository with:

- Build host Ubuntu version
- Full error log
- Whether `INSTALL_OPTIONAL` was set
- Output of `df -h` and `free -h`
