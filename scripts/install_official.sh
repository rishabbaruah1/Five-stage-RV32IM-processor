#!/bin/bash
# Installs the official RISC-V architecture tests and the Sail reference model
# under ~/tools, at the versions pinned in versions.env.
# Runs on the Bash 3.2 that ships with macOS.
set -euo pipefail
cd "$(dirname "$0")/.."
. ./versions.env
. scripts/lib.sh

case "$(uname -s)-$(uname -m)" in
  Darwin-arm64) platform=Mac-arm64;    want=$SAIL_SHA256_DARWIN_ARM64 ;;
  Linux-x86_64) platform=Linux-x86_64; want=$SAIL_SHA256_LINUX_X64 ;;
  *) echo "No pinned Sail model for $(uname -s) $(uname -m)" >&2; exit 1 ;;
esac

mkdir -p "$HOME/tools"
suite=$HOME/tools/riscv-arch-test-$ACT_VERSION
if [ ! -d "$suite" ]; then
  git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$ACT_VERSION" \
    https://github.com/riscv/riscv-arch-test "$suite"
fi
commit=$(git -C "$suite" rev-parse HEAD)
if [ "$commit" != "$ACT_COMMIT" ]; then
  echo "riscv-arch-test $ACT_VERSION is at $commit, expected $ACT_COMMIT" >&2
  exit 1
fi
echo "Installed: $suite"

sail=$HOME/tools/sail-riscv-$SAIL_VERSION
if [ ! -x "$sail/bin/sail_riscv_sim" ]; then
  work=$(mktemp -d "${TMPDIR:-/tmp}/sail.XXXXXX")
  trap 'rm -rf "$work"' EXIT
  download_verified "https://github.com/riscv/sail-riscv/releases/download/$SAIL_VERSION/sail-riscv-$platform.tar.gz" \
    "$want" "$work/sail.tar.gz"
  mkdir -p "$sail"
  tar xzf "$work/sail.tar.gz" -C "$sail" --strip-components=1
fi
echo "Installed: $sail"
