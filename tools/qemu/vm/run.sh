#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/../../.." && pwd)

exec qemu-system-x86_64 \
  -name dreamKIT-development \
  -machine q35,accel=kvm \
  -cpu host \
  -m 4096 \
  -smp 4 \
  -drive file="$SCRIPT_DIR/dreamkit-amd64.qcow2",if=virtio,format=qcow2 \
  -drive file="$SCRIPT_DIR/cidata.img",if=virtio,format=raw,readonly=on \
  -netdev user,id=net0,hostfwd=tcp::2222-:22 \
  -device virtio-net-pci,netdev=net0 \
  -fsdev local,id=repo_fs,path="$REPO_ROOT",security_model=mapped-xattr \
  -device virtio-9p-pci,fsdev=repo_fs,mount_tag=repo \
  -vga virtio \
  -device virtio-keyboard-pci \
  -device virtio-mouse-pci \
  -display gtk \
  -usb \
  -device usb-tablet \
  -no-reboot
