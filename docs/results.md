# Results

This document describes the original two-stage baseline. See the [five-stage design](pipeline.md)
and [measurement protocol](measurements.md) for the extension.

The checked-in measurements below come from simulation or open-source FPGA tools. The project has also been built
with Vivado and run on a physical board, but those reports and measurements are not included in this repository.
Each chart is drawn by `make media` from the linked data file.

## Tests

[All 225 results](evidence/simulation/release/regression-results.csv), commit `c79ff14`. Simulated.

![Tests by area](media/tests-by-area.svg)

[Injected bugs](evidence/simulation/release/injected-bugs.csv), one run of the whole regression for each bug.
Simulated.

![Injected bugs](media/injected-bugs.svg)

Every bug is caught by at least one unit or processor test, so none of them needs the slower firmware tests
to be found.

## Speed

[Counts](evidence/simulation/release/instruction-counts.csv) of complete programs, including start-up and serial
output, commit `cbf23c4`. Simulated.

![Cycles per instruction](media/cycles-per-instruction.svg)

| Program | Test | Instructions | Cycles | Cycles per instruction |
| --- | --- | --- | --- | --- |
| Memory march test | `S-SOC-02` | 750,585 | 1,191,990 | 1.59 |
| Interrupted computation | `S-SOC-05` | 153,715 | 247,451 | 1.61 |
| Interrupt-driven UART | `S-SOC-09` | 459,885 | 790,486 | 1.72 |
| Overlapping interrupts | `S-SOC-10` | 235,450 | 424,110 | 1.80 |
| Echo at 115,200 baud | `S-SOC-14` | 29,182,882 | 51,525,077 | 1.77 |
| Self-test | `S-SOC-15` | 536,918 | 923,470 | 1.72 |
| Boot loader and hello | `S-SOC-16` | 3,961,162 | 7,243,573 | 1.83 |

Programs that send or receive serial data spend much of their time polling a register. Each poll is a
4-cycle bus access followed by a taken branch, which raises their average.

## Clock

[Data](evidence/route/README.md), five placement seeds for each change. **Routed with nextpnr.** AC-6 will be decided
by Vivado's report.

![Clock frequency after each change](media/timing-steps.svg)

[Timing closure](phase-reviews/phase-7.md#timing-closure) explains the changes.

## Size

[After place and route](evidence/route/README.md), the largest of five placements. **Routed with nextpnr.**

![Share of the FPGA](media/fpga-size.svg)

[By module](evidence/estimates/size.json), from `fpga/estimate.sh`. **Estimated** with Yosys before placement.

![LUTs by module](media/luts-by-module.svg)

The modules add up to more than the first chart shows, because Yosys could not optimize across their borders in
that run.

| Module | LUTs |
| --- | --- |
| Control registers | 634 |
| ALU | 479 |
| Pipeline control | 323 |
| GPIO | 250 |
| Timer | 193 |
| Bus and memories | 191 |
| UART | 184 |
| Register file | 112 |
| Decoder | 106 |
| Load/store unit | 92 |
| System info | 72 |
| Interrupt controller | 12 |
| Sum | 2,648 |
