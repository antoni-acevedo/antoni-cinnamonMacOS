#!/usr/bin/env bash
set -Eeuo pipefail

ISO="${1:-/tmp/opencode/cinnamon-macos-vm/linuxmint-22.3-cinnamon-64bit.iso}"
PAYLOAD_DISK="/tmp/opencode/cinnamon-macos-vm/project.vfat"
EXPECTED="a081ab202cfda17f6924128dbd2de8b63518ac0531bcfe3f1a1b88097c459bd4"
QEMU="$(command -v qemu-system-x86_64 || true)"
[[ -n "$QEMU" ]] || { echo "Falta qemu-system-x86_64" >&2; exit 1; }
[[ -f "$ISO" ]] || { echo "No existe el ISO: $ISO" >&2; exit 1; }
ACTUAL="$(sha256sum "$ISO" | awk '{print $1}')"
[[ "$ACTUAL" == "$EXPECTED" ]] || { echo "SHA-256 incorrecto para ISO Mint 22.3" >&2; exit 1; }

set -- \
  -name cinnamon-macos-test \
  -machine q35,accel=kvm -cpu host -smp 4 -m 6144 \
  -cdrom "$ISO" -boot order=d -snapshot \
  -nic user,model=virtio-net-pci \
  -vnc 127.0.0.1:7 \
  -no-reboot
if [[ -f "$PAYLOAD_DISK" ]]; then
  set -- "$@" -drive "file=$PAYLOAD_DISK,format=raw,if=virtio,readonly=on"
fi
exec "$QEMU" "$@"
