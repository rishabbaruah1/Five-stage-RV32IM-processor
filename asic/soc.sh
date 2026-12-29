#!/bin/bash
# Keep the SRAM and ROM read/write interfaces at the physical block boundary.
set -euo pipefail
cd "$(dirname "$0")/.."
export RV_ROOT="$PWD"
: "${ORFS:?Set ORFS to the absolute path of OpenROAD-flow-scripts}"
mkdir -p build/chip
mapfile -t sources < rtl/soc.f
sv2v -DEXTERNAL_ARRAYS --top=soc_top "${sources[@]}" >build/chip/top.tmp
if ! cmp -s build/chip/top.tmp build/chip/top.v; then
  mv build/chip/top.tmp build/chip/top.v
fi
make -C "$ORFS/flow" DESIGN_CONFIG="$PWD/asic/config.mk" WORK_HOME="$PWD/build/chip" \
    DESIGN_NAME=soc_top VERILOG_FILES="$PWD/build/chip/top.v" SDC_FILE="$PWD/asic/soc.sdc" \
    YOSYS_EXE="$(command -v yosys)" OPENROAD_EXE="$(command -v openroad)" \
    NUM_CORES="${NUM_CORES:-6}" "${@:-all}"
