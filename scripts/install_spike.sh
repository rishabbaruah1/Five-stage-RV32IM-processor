#!/bin/bash
# Keep both source revisions local to this build. Requires dtc and C++20.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD/build/spike
mkdir -p "$root/build"
fetch() {
  local dir=$1 repo=$2 rev=$3
  git init -q "$dir"
  git -C "$dir" fetch --depth 1 "https://github.com/$repo.git" "$rev"
  git -C "$dir" checkout -q --detach "$rev"
}
fetch "$root/src" riscv-software-src/riscv-isa-sim 7d673bdd2582a39e39d128167c80d0e068124f5d
fetch "$root/src/berkeley-softfloat-3" ucb-bar/berkeley-softfloat-3 c7108fe3ed4138751b141840b1cc359af0f1d445
cd "$root/build"
../src/configure --without-boost --without-boost-asio --without-boost-regex CXXFLAGS="-O1 -g0"
make -j "${JOBS:-4}" spike
