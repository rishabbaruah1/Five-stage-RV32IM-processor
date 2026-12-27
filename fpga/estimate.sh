#!/bin/bash
# Estimates the FPGA size of the SoC with open-source tools. This is not an
# acceptance result: only the post-route Vivado report counts.
#
# Needs sv2v and yosys. Set SV2V and YOSYS if they are not on PATH.
set -eu
cd "$(dirname "$0")/.."

work=build/estimate
mkdir -p "$work"
cp build/fw/boot/boot.hex "$work/boot.mem"
cp build/fw/apps/monitor.hex "$work/program.mem"
# shellcheck disable=SC2046
"${SV2V:-sv2v}" --top=soc_top $(cat rtl/soc.f) > "$work/soc.v"
cd "$work"
"${YOSYS:-yosys}" -q -p '
  read_verilog -sv soc.v
  chparam -set ROM_INIT "boot.mem" -set RAM_INIT "program.mem" soc_top
  synth_xilinx -family xc7 -flatten -abc9 -top soc_top
  tee -o estimate.txt stat -tech xilinx'
# A second run keeps the modules separate, to compare them with each other.
"${YOSYS:-yosys}" -q -p '
  read_verilog -sv soc.v
  chparam -set ROM_INIT "boot.mem" -set RAM_INIT "program.mem" soc_top
  synth_xilinx -family xc7 -abc9 -noiopad -noclkbuf -top soc_top
  tee -o hierarchy.txt stat -tech xilinx -hierarchy' > /dev/null
cat estimate.txt
