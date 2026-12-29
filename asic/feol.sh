#!/bin/bash
# Supplemental FEOL pass on a private copy of the ORFS deck.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ORFS:?Set ORFS}"
variant=${1:-resized}
top=${2:-rv32_core}
out="$PWD/build/$variant"
gds="$out/results/sky130hd/$top/base/6_final.gds"
deck="$ORFS/flow/platforms/sky130hd/drc/sky130hd_drc.py"
sed -e 's/^FEOL = False/FEOL = True/' -e 's/^BEOL = True/BEOL = False/' \
    -e 's/^OFFGRID = True/OFFGRID = False/' "$deck" >"$out/feol.py"
grep -q '^FEOL = True' "$out/feol.py"
python3 "$ORFS/flow/util/klayout_drc.py" --deck="$out/feol.py" --in-gds="$gds" \
    --report-file="$out/feol.lyrdb" | tee "$out/feol.log"
grep -q 'FEOL section' "$out/feol.log"
grep -Eq 'Total violations: 0$' "$out/feol.log"
