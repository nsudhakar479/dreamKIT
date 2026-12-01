#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)
VM_DIR=${QEMU_VM_DIR:-"$SCRIPT_DIR/vm"}
IMAGE_URL=${UBUNTU_CLOUD_IMAGE_URL:-"https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"}
BASE_IMAGE="$VM_DIR/noble-server-cloudimg-amd64.img"
DISK_IMAGE="$VM_DIR/dreamkit-amd64.qcow2"
SEED_IMAGE="$VM_DIR/cidata.img"

mkdir -p "$VM_DIR"

if [[ ! -e /dev/kvm || ! -r /dev/kvm || ! -w /dev/kvm ]]; then
    echo "KVM is unavailable; /dev/kvm must be readable and writable." >&2
    exit 1
fi

if [[ ! -f "$BASE_IMAGE" ]]; then
    echo "Downloading Ubuntu 24.04 cloud image..."
    curl -fL "$IMAGE_URL" -o "$BASE_IMAGE"
fi

if [[ ! -f "$DISK_IMAGE" ]]; then
    qemu-img create -f qcow2 -F qcow2 -b "$BASE_IMAGE" "$DISK_IMAGE" 20G
fi

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

cat > "$TMP_DIR/meta-data" <<EOF
instance-id: dreamkit-qemu
local-hostname: dreamkit-qemu
EOF

cat > "$TMP_DIR/user-data" <<'EOF'
#cloud-config
package_update: true
package_upgrade: false
packages:
  - openssh-server
  - xfce4
  - lightdm
  - dbus-x11
  - x11-xserver-utils
  - build-essential
  - cmake
  - git
  - qt6-base-dev
  - qt6-base-private-dev
  - qt6-declarative-dev
  - qt6-declarative-private-dev
  - libssl-dev
  - libboost-all-dev
  - libglx-mesa0
  - libgl1
  - libopengl0
  - curl
  - wget
  - dosfstools
ssh_pwauth: true
chpasswd:
  expire: false
  users:
    - name: dreamkit
      password: dreamkit
      type: text
users:
  - default
  - name: dreamkit
    groups: [adm, cdrom, sudo, dip, plugdev]
    sudo: ALL=(ALL) NOPASSWD:ALL
    shell: /bin/bash
runcmd:
  - [systemctl, enable, --now, lightdm]
  - [bash, -lc, 'modprobe 9pnet_virtio || true; modprobe 9p || true; mkdir -p /mnt/dreamkit']
  - [bash, -lc, 'grep -q "repo /mnt/dreamkit 9p" /etc/fstab || echo "repo /mnt/dreamkit 9p trans=virtio,version=9p2000.L,msize=65536 0 0" >> /etc/fstab']
  - [bash, -lc, 'mount -a || true']
EOF

truncate -s 16M "$SEED_IMAGE"
mkfs.vfat -n cidata "$SEED_IMAGE" >/dev/null
mcopy -i "$SEED_IMAGE" "$TMP_DIR/user-data" ::/user-data
mcopy -i "$SEED_IMAGE" "$TMP_DIR/meta-data" ::/meta-data

cat > "$VM_DIR/run.sh" <<EOF
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR=\$(cd "\$(dirname "\${BASH_SOURCE[0]}")" && pwd)
REPO_ROOT=\$(cd "\$SCRIPT_DIR/../../.." && pwd)

exec qemu-system-x86_64 \\
  -name dreamKIT-development \\
  -machine q35,accel=kvm \\
  -cpu host \\
  -m 4096 \\
  -smp 4 \\
  -drive file="\$SCRIPT_DIR/dreamkit-amd64.qcow2",if=virtio,format=qcow2 \\
  -drive file="\$SCRIPT_DIR/cidata.img",if=virtio,format=raw,readonly=on \\
  -netdev user,id=net0,hostfwd=tcp::2222-:22 \\
  -device virtio-net-pci,netdev=net0 \\
  -fsdev local,id=repo_fs,path="\$REPO_ROOT",security_model=mapped-xattr \\
  -device virtio-9p-pci,fsdev=repo_fs,mount_tag=repo \\
  -vga virtio \\
  -device virtio-keyboard-pci \\
  -device virtio-mouse-pci \\
  -display gtk \\
  -usb \\
  -device usb-tablet \\
  -no-reboot
EOF
chmod +x "$VM_DIR/run.sh"

cat > "$VM_DIR/README.txt" <<EOF
DreamKIT QEMU VM

Start:  $VM_DIR/run.sh
SSH:    ssh -p 2222 dreamkit@localhost
Login:  dreamkit / dreamkit
Shared: mount -t 9p repo /mnt/dreamkit -o trans=virtio,version=9p2000.L
EOF

printf '\nQEMU VM image prepared in %s\n' "$VM_DIR"
printf 'Start it with: %s/run.sh\n' "$VM_DIR"
printf 'SSH login: ssh -p 2222 dreamkit@localhost (password: dreamkit)\n'
