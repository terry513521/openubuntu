# openubuntu Makefile — convenience wrapper around build.sh
# Run on Ubuntu/Linux build hosts only.

.PHONY: iso clean deps help test-qemu

iso:
	sudo ./build.sh

clean:
	sudo ./build.sh --clean

deps:
	sudo apt-get update
	sudo apt-get install -y \
		debootstrap \
		squashfs-tools \
		xorriso \
		grub-efi-amd64-bin \
		grub-pc-bin \
		grub-common \
		rsync

help:
	@echo "openubuntu build targets:"
	@echo "  make deps     Install build dependencies on Ubuntu"
	@echo "  make iso      Build the ISO (requires root)"
	@echo "  make clean    Remove build artifacts"
	@echo "  make test-qemu  Boot ISO in QEMU (after build)"

ISO := $(wildcard output/openubuntu-*.iso)

test-qemu:
	@if [ -z "$(ISO)" ]; then echo "No ISO found in output/ — run make iso first"; exit 1; fi
	qemu-system-x86_64 -m 4096 -smp 2 -enable-kvm \
		-cdrom "$(ISO)" \
		-boot d -vga virtio
