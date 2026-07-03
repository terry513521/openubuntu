# openubuntu

**openubuntu** is an open-source, minimal Ubuntu-based Linux distribution with the KDE Plasma desktop. It targets users who want a lightweight, customizable desktop OS built from standard Ubuntu packages — without the full Kubuntu application bundle.

Built ISOs are **live/session images** (boot from USB, try openubuntu) with hooks for a future Calamares or Ubiquity installer.

| | |
|---|---|
| **Base** | Ubuntu 24.04 LTS (noble) |
| **Desktop** | KDE Plasma (minimal) |
| **License** | [GPL-3.0-or-later](LICENSE) |
| **Build host** | Ubuntu 22.04 or 24.04 (Linux only) |

## Features

- Minimal package selection: systemd, NetworkManager, casper live boot, lean Plasma stack
- Custom branding: `/etc/os-release`, hostname, motd, KDE skel defaults
- Scripted pipeline: debootstrap → chroot → packages → branding → squashfs ISO
- Optional packages: Firefox, `linux-firmware`, Calamares (off by default)

## Prerequisites

Build on **Ubuntu 22.04 or 24.04** (amd64). Windows and macOS cannot run this pipeline natively — use WSL2, a VM, or a dedicated Linux machine.

### Building from Windows

Use WSL2 with Ubuntu 22.04/24.04. See **[docs/WINDOWS.md](docs/WINDOWS.md)** for setup, then run:

```bash
./wsl-build.sh
```

From PowerShell: `wsl -d Ubuntu-24.04 -- bash /mnt/c/Users/com/openubuntu/wsl-build.sh`

```bash
sudo apt-get update
sudo apt-get install -y debootstrap squashfs-tools xorriso \
  grub-efi-amd64-bin grub-pc-bin grub-common rsync
```

Or: `make deps`

**Hardware:** ~20 GB free disk, 4+ GB RAM, internet access for package downloads.

## Quick start

```bash
git clone https://github.com/openubuntu/openubuntu.git
cd openubuntu
chmod +x build.sh scripts/*.sh
sudo ./build.sh
```

The ISO appears at `output/openubuntu-<version>-noble-amd64.iso`.

With optional packages (browser, firmware, Calamares):

```bash
sudo INSTALL_OPTIONAL=1 ./build.sh
```

Clean artifacts:

```bash
sudo ./build.sh --clean
# or: make clean
```

## Project structure

```
openubuntu/
├── build.sh                 # Main entry point
├── wsl-build.sh             # WSL2 helper (Windows → Linux build)
├── Makefile                 # make iso | deps | clean | test-qemu
├── LICENSE                  # GPL-3.0-or-later
├── config/
│   ├── version              # Version and Ubuntu suite
│   ├── apt/sources.list     # Ubuntu mirror configuration
│   ├── branding/            # os-release, hostname, motd, wallpaper
│   ├── packages/            # Curated package manifests
│   ├── chroot/              # Bootstrap defaults (locale, live user)
│   └── calamares/           # Installer stub (optional)
├── scripts/
│   ├── 01-debootstrap.sh    # Phase 1: minimal rootfs
│   ├── 02-chroot-setup.sh   # Phase 2: locale, casper, users
│   ├── 03-install-packages.sh
│   ├── 04-apply-branding.sh
│   ├── 05-create-iso.sh     # squashfs + xorriso
│   └── lib/common.sh
├── docs/BUILD.md            # Detailed build & troubleshooting guide
├── docs/WINDOWS.md          # WSL2 build guide for Windows hosts
├── build/                   # (generated) chroot, ISO staging
└── output/                  # (generated) ISO files
```

## Package choices

### Base (`config/packages/base.txt`)

Core system: systemd, NetworkManager, sudo, GRUB, generic kernel, casper (live boot), essential CLI tools.

### Plasma minimal (`config/packages/plasma.txt`)

| Included | Rationale |
|----------|-----------|
| `plasma-desktop`, `plasma-workspace` | Core KDE shell |
| `sddm` | Lightweight KDE display manager |
| `konsole`, `dolphin` | Terminal and file manager |
| `breeze*` | Default theme without extra apps |
| `pipewire` | Standard audio on Ubuntu 24.04 |
| `plasma-discover` | GUI package management |

**Excluded** (vs full Kubuntu): `kubuntu-desktop`, `kde-full`, office suites, Kontact, Kdenlive, games, Akregator, and other KDE Applications megapackages.

### Optional (`config/packages/optional.txt`)

Not installed unless `INSTALL_OPTIONAL=1`:

- **firefox** — default browser candidate (Chromium is an alternative; document your choice)
- **linux-firmware** — recommended for real hardware, increases ISO size
- **calamares** — graphical installer (stub config in `config/calamares/`)

### Installer note

This scaffold produces a **live ISO**. For disk installation:

1. **Calamares** (recommended for custom distros): enable in optional packages, expand `config/calamares/`
2. **Ubiquity** (Ubuntu's installer): add `ubiquity` + `ubiquity-frontend-kde` — heavier, Kubuntu-like

See `config/calamares/README.md`.

## Testing the ISO

```bash
make test-qemu
```

Or see [docs/BUILD.md](docs/BUILD.md) for QEMU, VirtualBox, and USB instructions.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Test ISO builds on Ubuntu 24.04 when changing packages or scripts
4. Open a pull request with a clear description

Package changes should include a comment in the manifest explaining why.

## License

Build scripts and configuration in this repository are licensed under **GPL-3.0-or-later**. See [LICENSE](LICENSE).

Binary packages inside built ISOs are subject to their upstream licenses (Ubuntu, KDE, etc.).
