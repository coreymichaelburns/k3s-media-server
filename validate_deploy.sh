#!/usr/bin/env bash
# Validate and (optionally) install kubeval, then run kubectl dry-run and kubeval
set -euo pipefail

manifest="${1:-media_stack_k3s.yaml}"

echo "Manifest: $manifest"

if [ ! -f "$manifest" ]; then
  echo "Error: manifest '$manifest' not found." >&2
  exit 3
fi

# kubectl dry-run (client-side)
if command -v kubectl >/dev/null 2>&1; then
  echo "\n== kubectl client dry-run =="
  kubectl apply --dry-run=client -f "$manifest" || echo "kubectl dry-run failed" >&2
else
  echo "Warning: kubectl not found in PATH. Skipping kubectl dry-run." >&2
fi

# kubeval check
if command -v kubeval >/dev/null 2>&1; then
  echo "\n== kubeval validation =="
  kubeval "$manifest" || echo "kubeval reported issues" >&2
  exit 0
fi

# kubeval not found — offer to install to ~/.local/bin
read -r -p "kubeval not found. Install kubeval to ~/.local/bin? [y/N]: " answer
answer=${answer:-N}
if [[ "$answer" =~ ^[Yy]$ ]]; then
  echo "Installing kubeval to ~/.local/bin..."
  mkdir -p "$HOME/.local/bin"
  tmpdir=$(mktemp -d)
  arch=$(uname -m)
  case "$arch" in
    x86_64) arch=amd64 ;;
    aarch64|arm64) arch=arm64 ;;
    *) echo "Unsupported arch: $arch" >&2; rm -rf "$tmpdir"; exit 4 ;;
  esac
  os=linux
  file="kubeval-${os}-${arch}.tar.gz"
  url="https://github.com/instrumenta/kubeval/releases/latest/download/${file}"
  echo "Downloading $url"
  if ! curl -fsSL -o "$tmpdir/$file" "$url"; then
    echo "Failed to download kubeval from $url" >&2
    rm -rf "$tmpdir"
    exit 5
  fi
  tar -xzf "$tmpdir/$file" -C "$tmpdir"
  if [ ! -f "$tmpdir/kubeval" ]; then
    echo "kubeval binary not found in archive" >&2
    rm -rf "$tmpdir"
    exit 6
  fi
  mv "$tmpdir/kubeval" "$HOME/.local/bin/"
  chmod +x "$HOME/.local/bin/kubeval"
  rm -rf "$tmpdir"
  echo "kubeval installed to ~/.local/bin. Ensure ~/.local/bin is in your PATH (for fish: add 'set -Ua fish_user_paths ~/.local/bin' to config)."
  echo "\n== kubeval validation =="
  "$HOME/.local/bin/kubeval" "$manifest" || echo "kubeval reported issues" >&2
  exit 0
else
  echo "Skipping kubeval installation and validation." >&2
  exit 0
fi
