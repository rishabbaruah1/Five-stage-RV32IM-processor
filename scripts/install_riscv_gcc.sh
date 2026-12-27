#!/bin/bash
# Installs the pinned RISC-V compiler under ~/tools, where the Makefile looks
# for it. Nothing outside that folder is changed.
# Runs on the Bash 3.2 that ships with macOS.
set -euo pipefail
cd "$(dirname "$0")/.."
. ./versions.env
. scripts/lib.sh

case "$(uname -s)-$(uname -m)" in
  Darwin-arm64)  platform=darwin-arm64; want=$RISCV_GCC_SHA256_DARWIN_ARM64 ;;
  Linux-x86_64)  platform=linux-x64;    want=$RISCV_GCC_SHA256_LINUX_X64 ;;
  *) echo "No pinned compiler for $(uname -s) $(uname -m)" >&2; exit 1 ;;
esac

name=xpack-riscv-none-elf-gcc-$RISCV_GCC_RELEASE
dest=$HOME/tools
if [ -x "$dest/$name/bin/riscv-none-elf-gcc" ]; then
  echo "Already installed: $dest/$name"
  exit 0
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/riscv-gcc.XXXXXX")
trap 'rm -rf "$work"' EXIT
url=https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack/releases/download
echo "Downloading $name for $platform (about 400 MB)"
download_verified "$url/v$RISCV_GCC_RELEASE/$name-$platform.tar.gz" "$want" "$work/gcc.tar.gz"

mkdir -p "$dest"
tar xzf "$work/gcc.tar.gz" -C "$dest"
echo "Installed: $dest/$name"
