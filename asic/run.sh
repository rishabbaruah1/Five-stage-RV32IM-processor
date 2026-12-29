#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export RV_ROOT="$PWD"
: "${ORFS:?Set ORFS to the absolute path of OpenROAD-flow-scripts}"
mkdir -p build/asic
sv2v --top=rv32_core rtl/common/rv32_pkg.sv rtl/core/*.sv > build/asic/core.tmp
if ! cmp -s build/asic/core.tmp build/asic/core.v; then
  mv build/asic/core.tmp build/asic/core.v
fi
make -C "$ORFS/flow" DESIGN_CONFIG="$PWD/asic/config.mk" WORK_HOME="$PWD/build/asic" \
    YOSYS_EXE="$(command -v yosys)" OPENROAD_EXE="$(command -v openroad)" \
    NUM_CORES="${NUM_CORES:-4}" "${@:-all}"
