# SKY130 physical implementation

The reference CPU and the reference SoC logic are separate hardening experiments.
Both use the two-stage RV32I implementation. The CPU exposes instruction, data
and interrupt ports. The SoC also includes bus decoding, APB, UART, timer, GPIO,
interrupt control and system information. The `EXTERNAL_ARRAYS` configuration
brings the synchronous dual-port RAM and ROM interfaces out to the block boundary.
It does not replicate 68 KiB of memory in flip-flops. The [boundary test](../asic/sim.py)
reattaches the behavioral arrays and runs [16 firmware tests](evidence/expansion/arrays.csv).

## Implementation and assumptions

The flow uses sv2v 0.0.13, Yosys 0.71+164 (9e75a4385), OpenROAD
26Q4-4932-g463a21e510 and KLayout Python 0.30.14. The technology data and decks
come from the sky130hd platform in OpenROAD-flow-scripts (ORFS). Clock period
40 ns, uncertainty 0.25 ns, input and output delay budgets 4 ns, input transition
0.2 ns and output load 0.02 pF are design assumptions. Timing uses extracted
parasitics and the typical 1.8 V, 25 °C high-density library. No operating-range
guarantee follows from a single corner.

1. Yosys maps the logic to standard cells. ORFS initializes a square floorplan
   at nominal 38% utilization, creates rows, places pins, inserts taps and
   generates the platform power distribution network.
2. Global and detailed placement optimize wire length and legality. CTS builds
   a propagated clock tree. Global and detailed routing connect the design and
   antenna repair inserts diodes.
3. The [post-route ECO](../asic/resize.tcl) substitutes larger drive strengths
   for four cells in each design, checks placement and reroutes. It checks
   mapped instance names and masters before making changes.
4. ORFS adds fillers, extracts RC, writes SPEF, runs timing and power analysis,
   then streams GDSII. KLayout compares layout extraction with the generated
   CDL and runs the default BEOL and off-grid/angle checks.
5. [The result checker](../asic/check.py) reopens each stream, checks the top,
   margin values, final router and antenna records, DRC count, LVS message and
   report timestamps. A successful Make process alone is insufficient.

| Metric | CPU block | SoC logic |
| --- | ---: | ---: |
| Mapped area before placement, µm² | 82,322.7 | 128,577.1 |
| Final instance area excluding filler, µm² | 92,153.4 | 145,881 |
| GDS bounding box, µm | 467.445 × 467.445 | 583.685 × 583.685 |
| Final utilization | 42.85% | 43.34% |
| Worst setup slack, ns | +23.722 | +24.220 |
| Worst hold slack, ns | +0.199 | +0.172 |
| Minimum slew margin, ns | +0.04633 | +0.03884 |
| Minimum capacitance margin, pF | +0.001314 | +0.000701 |
| Vectorless power estimate, mW | 3.818 | 6.513 |
| Detailed route errors | 0 | 0 |
| Antenna net / pin errors | 0 / 0 | 0 / 0 |
| Default KLayout deck violations | [0](evidence/sky130/drc.txt) | [0](evidence/sky130/soc/drc.txt) |
| KLayout LVS | [Match](evidence/sky130/lvs.txt) | [Match](evidence/sky130/soc/lvs.txt) |
| Stream and margin checks | [CPU](evidence/sky130/check.txt) | [SoC](evidence/sky130/soc/check.txt) |

The power estimates use default tool switching assumptions without a workload
activity file. Cell area uses the final non-filler entry in the metrics, not the
entire occupied row area. The raw ORFS JSON repeats some keys.
[Standalone CPU reports](evidence/sky130) · [SoC reports](evidence/sky130/soc).

### Engineering change

Initial CPU extraction reported ten slew and three capacitance violations. Two
XOR gates and a four-input NOR were enlarged. The integer summary then showed zero
although full-precision capacitance slack remained −0.000342 pF on `_11911_/Y`.
Changing the O21AI driver as well and re-extracting restored positive margin.
The SoC independently had 24 slew and four capacitance violations. The repairs
upsized two NOR3 drivers, a NOR2 and a MUX2I. Each revised stream has its own
verification outputs. The [original CPU report](evidence/sky130/pre-resize/6_finish.rpt)
and [original SoC report](evidence/sky130/soc/pre-resize/6_finish.rpt) preserve
the initial failures.

![Clock tree in the two-stage CPU layout](evidence/sky130/final_clocks.webp)

![Routed SoC logic with external RAM and ROM ports](evidence/sky130/soc/final_routing.webp)

## Reproduction

Use Linux x86-64, Bash, GNU Make and a separate Python 3.12+ environment for
the physical flow. The processor simulations remain compatible with Python 3.9.
The following uses the upstream build procedure on Ubuntu 24.04. The setup step
installs machine dependencies. Execute from the project root with the simulation
and open FPGA dependencies already installed.

```bash
export ORFS="$HOME/tools/OpenROAD-flow-scripts"
git clone https://github.com/The-OpenROAD-Project/OpenROAD-flow-scripts.git "$ORFS"
(
  cd "$ORFS"
  git checkout b57f399ddc169b18491ebf8d9550a790b1b0c3bb
  git submodule update --init --recursive
  sudo ./setup.sh
  ./build_openroad.sh --local
)
source "$ORFS/env.sh"
export PATH="$HOME/tools/open-fpga/bin:$PATH"
sv2v --version
yosys -V
openroad -version
python3 -c 'from klayout.db import __version__ as version; print(version)'
make asic-core
make asic-soc
```

Verify the actual tool revisions before expecting the same mapped cell names.
The runs archived here used prebuilt tools and the pinned ORFS flow sources.
The source installation recipe has not been repeated on a fresh machine.
`make asic` stops after the initial CPU flow. `make asic-core` also applies the
ECO and checks the resulting stream. `make asic-soc` runs the boundary regression,
the logic implementation and its separate ECO. The original results remain in
`build/asic` and `build/chip`. The final files are under
`build/resized/results/sky130hd/rv32_core/base` and
`build/soc-resized/results/sky130hd/soc_top/base`. Open `6_final.gds` in
KLayout. The hardware archive uses `asic/rv32_core` and `asic/soc_top`.

The default ORFS DRC deck disables FEOL. `asic/feol.sh` makes an isolated copy
and runs a supplemental FEOL-only check on the CPU layout. It does not alter
the default deck. The supplemental CPU run had no verdict after 18 minutes.
No FEOL pass is claimed for either layout. The SoC was checked with the default deck.

These are educational block layouts. The flow excludes integrated memory
macros, pad ring, ESD structures, packaging, scan insertion, multi-corner
closure, qualified foundry checks and silicon measurements.
