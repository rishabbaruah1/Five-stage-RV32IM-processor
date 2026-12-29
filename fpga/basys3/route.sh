#!/bin/bash
# Places and routes the Basys 3 design with open-source tools and writes a bitstream.
# Reports go to build/route. Run scripts/check_route.py afterwards (make route does).
#
#   route.sh [SEED...]
#
# Placement starts from random positions, so one seed says little about timing. Every
# seed is reported, and the bitstream comes from the first.
#
# This does not replace the Vivado build: AC-6 to AC-8 need Vivado's own reports.
set -euo pipefail
cd "$(dirname "$0")/../.."

tools=${OPEN_FPGA:-$HOME/tools/open-fpga}
part=xc7a35tcpg236-1
seeds=("${@:-1}")
work=build/route
extra=()
if [ "${PIPE5:-0}" = 1 ]; then
  work=build/route-pipe
  extra=(-DPIPE5 -DIC=1 -DDC=1 -DBP=1)
  if [ "${PIPE25:-0}" = 1 ]; then
    work=build/route-pipe25
    extra+=(-DPIPE25)
  fi
  if [ "${PIPE40:-0}" = 1 ]; then
    work=build/route-pipe40
    extra+=(-DPIPE40)
  fi
  if [ "${RELAX_BYPASS:-0}" = 1 ]; then
    work="$work-relaxed"
    extra+=(-DRELAX_BYPASS)
  fi
  while read -r source; do extra+=("$source"); done < rtl/pipe.f
fi

if [ ! -e "$tools/complete" ]; then
  echo "Tools not found in $tools. Run: scripts/install_open_fpga.sh" >&2
  exit 2
fi
mkdir -p "$work"
rm -f "${work:?}"/*
cp build/fpga/boot.mem build/fpga/program.mem "$work"

# sv2v, because Yosys reads only part of SystemVerilog
# shellcheck disable=SC2046
"$tools/bin/sv2v" --top=basys3_top $(cat rtl/soc.f) "${extra[@]}" fpga/basys3/basys3_top.sv > "$work/soc.v"

echo "Synthesis"
(cd "$work" && "$tools/bin/yosys" -q -l yosys.log -p '
  read_verilog -sv soc.v
  synth_xilinx -family xc7 -flatten -abc9 -top basys3_top
  write_json soc.json' > /dev/null 2>&1) || { tail "$work/yosys.log"; exit 1; }

for seed in "${seeds[@]}"; do
  echo "Place and route, seed $seed"
  # Missing the target frequency is an error in nextpnr too, but the reports should
  # exist in any case. check_route.py decides.
  "$tools/bin/nextpnr-himbaechel" --quiet --timing-allow-fail --seed "$seed" \
    --device "$part" --chipdb "$tools/chipdb-xc7a50t.bin" --json "$work/soc.json" \
    -o xdc=fpga/basys3/basys3.xdc -o hold-fix -o fasm="$work/seed$seed.fasm" \
    --report "$work/seed$seed.json" --log "$work/seed$seed.log" > /dev/null 2>&1 ||
    { tail "$work/seed$seed.log"; exit 1; }
done

echo "Bitstream"
database=$tools/prjxray-db/artix7
PYTHONPATH=$tools/prjxray "$tools/venv/bin/python" -W ignore "$tools/prjxray/utils/fasm2frames.py" \
  --db-root "$database" --part "$part" "$work/seed${seeds[0]}.fasm" "$work/basys3_top.frames"
"$tools/prjxray/build/tools/xc7frames2bit" --part_file "$database/$part/part.yaml" \
  --part_name "$part" --frm_file "$work/basys3_top.frames" --output_file "$work/basys3_top.bit"
