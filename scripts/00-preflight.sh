#!/usr/bin/env bash
# Read-only preflight: facts every node must report before the runbook starts.
set -euo pipefail

echo "=== Preflight on $(hostname) ==="
echo "[1/6] Flushing OS page cache (unified memory: page cache understates MemAvailable)"
sudo -S -p '' sh -c 'sync; echo 3 > /proc/sys/vm/drop_caches'

echo "[2/6] Architecture, kernel, page size, NVIDIA driver:"
printf "  Arch: %s | Kernel: %s | PageSize: %s | Driver: %s\n" \
  "$(uname -m)" "$(uname -r)" "$(getconf PAGESIZE)" "$(cat /sys/module/nvidia/version 2>/dev/null || echo unknown)"

echo "[3/6] Memory and swap:"
free -m | head -n 2
swapon --show || true

echo "[4/6] Free disk on /:"
df -BG --output=target,avail /

echo "[5/6] GPU (memory.total = [N/A] on DGX Spark unified memory is expected):"
nvidia-smi --query-gpu=name,memory.total --format=csv

echo "[6/6] UEFI Display Reserved Memory status (expect: 06 00 00 00 00 00 02 00 00 = Auto, 512 MiB):"
EFI_VAR="/sys/firmware/efi/efivars/NvidiaDispFrmStatus-284e19b9-235f-4aab-ae4c-190456d1bd76"
if [ -r "$EFI_VAR" ] || sudo -S -p '' test -r "$EFI_VAR"; then
  sudo -S -p '' od -An -tx1 "$EFI_VAR"
else
  echo "  WARNING: UEFI variable not found at $EFI_VAR"
fi
