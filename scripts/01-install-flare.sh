#!/usr/bin/env bash
# Install flare from the GitHub release archive (manual extract: no auto-update, no APT).
set -euo pipefail

VER="${1:-v0.8.0}"
BASE="https://github.com/NVIDIA/hyperflare-inference/releases/download/${VER}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "Installing NVIDIA Hyperflare (${VER}) from the verified release archive..."
cd "$WORK"
curl -fsSLo flare-linux-arm64.tgz "${BASE}/flare-linux-arm64.tgz"
curl -fsSLo SHA256SUMS "${BASE}/SHA256SUMS"

grep ' flare-linux-arm64.tgz$' SHA256SUMS | sha256sum -c -
tar -xzf flare-linux-arm64.tgz
install -D -m 755 flare/flare "$HOME/.local/bin/flare"

export PATH="$HOME/.local/bin:$PATH"
echo "Installed: $(flare --version)"
echo "Ensure ~/.local/bin is in your shell PATH."
