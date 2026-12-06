#!/usr/bin/env bash
# Creates (but does not start) the faultlog-vm VirtualBox machine.
# Run from the repository root:  bash scripts/vm_create.sh
set -euo pipefail

NAME=faultlog-vm
IMAGE=vm/noble-server-cloudimg-amd64.vmdk   # Ubuntu 24.04 cloud image (checksum verified)
SEED=vm/seed.iso                            # cloud-init config (first-boot user, SSH key)
DISK=vm/$NAME.vdi
CPUS=2
MEMORY_MB=2048
DISK_MB=10240
SSH_PORT=2222                               # on the Mac; forwarded to port 22 in the VM

for f in "$IMAGE" "$SEED"; do
  [ -f "$f" ] || { echo "missing $f" >&2; exit 1; }
done
if VBoxManage showvminfo "$NAME" >/dev/null 2>&1; then
  echo "VM $NAME already exists; remove it first" >&2
  exit 1
fi

# The downloaded disk is a read-only-style stream image of about 3.5 GB.
# Convert it to VirtualBox's own format, then grow it to the size we want.
VBoxManage clonemedium disk "$IMAGE" "$DISK" --format VDI
VBoxManage modifymedium disk "$DISK" --resize "$DISK_MB"

VBoxManage createvm --name "$NAME" --ostype Ubuntu_64 --register

VBoxManage modifyvm "$NAME" \
  --cpus "$CPUS" --memory "$MEMORY_MB" --vram 16 \
  --hwvirtex on --nestedpaging on --paravirtprovider kvm \
  --ioapic on --rtcuseutc on --boot1 disk --boot2 none --boot3 none --boot4 none \
  --nic1 nat --nictype1 virtio \
  --natpf1 "ssh,tcp,127.0.0.1,$SSH_PORT,,22" \
  --uart1 0x3F8 4 --uartmode1 file "$PWD/vm/console.log"

VBoxManage storagectl "$NAME" --name SATA --add sata --controller IntelAhci
VBoxManage storageattach "$NAME" --storagectl SATA --port 0 --device 0 --type hdd --medium "$DISK"
VBoxManage storageattach "$NAME" --storagectl SATA --port 1 --device 0 --type dvddrive --medium "$SEED"

echo "created $NAME: $CPUS CPUs, ${MEMORY_MB} MB RAM, ${DISK_MB} MB disk, SSH on 127.0.0.1:$SSH_PORT"
