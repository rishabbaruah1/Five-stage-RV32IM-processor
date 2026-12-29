#!/bin/bash
# Run after baseline routing. Keep the original route and all signoff inputs separate.
set -euo pipefail
cd "$(dirname "$0")/.."
export ECO_TOP=${1:-rv32_core}
case "$ECO_TOP" in
  rv32_core) export ECO_HOME="$PWD/build/resized"
             base="${BASE_FLOW:-$PWD/build/asic}"
             run=asic/run.sh ;;
  soc_top)   export ECO_HOME="$PWD/build/soc-resized"
             base="$PWD/build/chip"
             run=asic/soc.sh ;;
  *) echo "unknown design" >&2; exit 2 ;;
esac
res="$ECO_HOME/results/sky130hd/${ECO_TOP}/base"
mkdir -p "$res"
cp "$base/results/sky130hd/${ECO_TOP}/base"/{5_2_route.odb,5_2_route.sdc,5_route.sdc} "$res/"
openroad -no_init -exit -threads "${ECO_THREADS:-2}" asic/resize.tcl | tee "$ECO_HOME/resize.log"
"$run" WORK_HOME="$ECO_HOME" do-5_3_fillcell do-5_route do-6_1_fill do-6_report
# Force fresh streams and decks even when rebuilding an existing variant.
rm -f "$res"/{6_final.gds,6_1_merged.gds,6_final.cdl,6_lvs.lvsdb} \
  "$ECO_HOME/objects/sky130hd/${ECO_TOP}/base/6_final_concat.cdl" \
  "$ECO_HOME/reports/sky130hd/${ECO_TOP}/base/6_drc.lyrdb"
"$run" WORK_HOME="$ECO_HOME" -o "$res/6_final.def" -o "$res/6_final.v" -j2 drc lvs
