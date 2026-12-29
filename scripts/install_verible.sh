#!/bin/bash
# Installs the pinned SystemVerilog linter of `make style` under ~/tools.
# Runs on the Bash 3.2 that ships with macOS.
set -euo pipefail
cd "$(dirname "$0")/.."
. ./versions.env
. scripts/lib.sh

case "$(uname -s)-$(uname -m)" in
  Darwin-*)     platform=macOS;               want=$VERIBLE_SHA256_MACOS ;;
  Linux-x86_64) platform=linux-static-x86_64; want=$VERIBLE_SHA256_LINUX_X64 ;;
  *) echo "No pinned Verible for $(uname -s) $(uname -m)" >&2; exit 1 ;;
esac

dest=$HOME/tools/verible-$VERIBLE_VERSION
if [ -x "$dest/bin/verible-verilog-lint" ]; then
  echo "Already installed: $dest"
  exit 0
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/verible.XXXXXX")
trap 'rm -rf "$work"' EXIT
url=https://github.com/chipsalliance/verible/releases/download/$VERIBLE_VERSION
download_verified "$url/verible-$VERIBLE_VERSION-$platform.tar.gz" "$want" "$work/verible.tar.gz"
mkdir -p "$dest"
tar xzf "$work/verible.tar.gz" -C "$dest" --strip-components=1
echo "Installed: $dest"
