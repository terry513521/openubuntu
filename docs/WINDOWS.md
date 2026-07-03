# Building openubuntu from Windows

ISO builds require Linux (`debootstrap`, `chroot`, `mksquashfs`). On Windows, use **WSL2** with Ubuntu 22.04 or 24.04.

For phase details, customization, and troubleshooting, see [BUILD.md](BUILD.md).

## 1. Install WSL2 + Ubuntu

In **PowerShell (Admin)**:

```powershell
wsl --install -d Ubuntu-24.04
```

Restart if prompted, then create your Linux user when Ubuntu first opens.

Check WSL version (should be 2):

```powershell
wsl -l -v
```

Upgrade an existing distro:

```powershell
wsl --set-version Ubuntu-24.04 2
```

## 2. Get the project into WSL

**Option A — clone inside WSL (recommended for speed):**

```bash
cd ~
git clone https://github.com/openubuntu/openubuntu.git
cd openubuntu
```

**Option B — use your Windows checkout via `/mnt/c`:**

| Windows | WSL |
|---------|-----|
| `C:\Users\com\openubuntu` | `/mnt/c/Users/com/openubuntu` |

```bash
cd /mnt/c/Users/com/openubuntu
```

Builds on `/mnt/c` work but are slower than a home-directory clone. Allow ~20 GB free on the target drive.

## 3. Run the build

From WSL:

```bash
chmod +x wsl-build.sh build.sh scripts/*.sh
./wsl-build.sh
```

The helper detects WSL, offers to install missing apt packages, then runs `sudo ./build.sh`.

**From PowerShell** (without opening a WSL shell):

```powershell
wsl -d Ubuntu-24.04 -- bash /mnt/c/Users/com/openubuntu/wsl-build.sh
```

Optional packages:

```bash
sudo INSTALL_OPTIONAL=1 ./wsl-build.sh
```

Clean artifacts:

```bash
./wsl-build.sh --clean
```

Output ISO:

```
output/openubuntu-<version>-noble-amd64.iso
```

## 4. Test the ISO with QEMU (WSL)

Install QEMU in WSL:

```bash
sudo apt-get install -y qemu-system-x86 qemu-utils ovmf
```

Boot the ISO (KVM when available):

```bash
cd ~/openubuntu   # or /mnt/c/Users/com/openubuntu
ISO=$(ls output/openubuntu-*.iso | head -1)
qemu-system-x86_64 -m 4096 -smp 2 -enable-kvm -cdrom "$ISO" -boot d -vga virtio
```

UEFI boot (closer to modern hardware):

```bash
qemu-system-x86_64 -m 4096 -smp 2 -enable-kvm \
  -bios /usr/share/ovmf/OVMF.fd \
  -cdrom "$ISO" -boot d
```

Or use the Makefile target after `make deps`:

```bash
make test-qemu
```

**GUI note:** QEMU opens a window on Windows when WSLg is enabled (default on Windows 11). On older setups, use [VcXsrv](https://sourceforge.net/projects/vcxsrv/) or test the ISO in VirtualBox/VMware on Windows instead.

## 5. CI alternative (no local build)

Push to GitHub and run **Actions → Build ISO → Run workflow** with **build_full_iso** enabled. The workflow validates on every push to `main`; the full ISO build is manual only because of runtime and artifact size.

## Common WSL issues

| Symptom | Mitigation |
|---------|------------|
| `sudo` password loops | Ensure your WSL user is in `sudo` group; run `sudo true` once |
| Slow build on `/mnt/c` | Clone to `~/openubuntu` |
| `mount` / chroot errors | Update WSL: `wsl --update`; retry `./wsl-build.sh --clean` then rebuild |
| QEMU black screen | Add `-vga std` or build with `INSTALL_OPTIONAL=1` for firmware |

WSL2 is best-effort for this pipeline; a native Ubuntu VM or bare metal is more reliable for production releases.
