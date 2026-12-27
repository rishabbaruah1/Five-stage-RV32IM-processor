# Results

Everything here is simulated or estimated. Nothing has been measured on hardware, and Vivado has not run.
Each chart is drawn by `make media` from the linked data file.

## Tests

[All 225 results](evidence/simulation/phase-6/regression-results.csv), commit `c79ff14`. Simulated.

![Tests by area](media/tests-by-area.svg)

[Injected bugs](evidence/simulation/phase-6/injected-bugs.csv), one run of the whole regression for each bug.
Simulated.

![Injected bugs](media/injected-bugs.svg)

Every bug is caught by at least one unit or processor test, so none of them needs the slower firmware tests
to be found.

## Speed

[Counts](evidence/simulation/phase-6/instruction-counts.csv) of complete programs, including start-up and serial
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

## Size

[Data](evidence/estimates/size.json) from `fpga/estimate.sh`. **Estimated** with Yosys before placement. AC-8 will be
decided by Vivado's report.

![Share of the FPGA](media/fpga-size.svg)

![LUTs by module](media/luts-by-module.svg)

The second chart adds up to more than the first, because Yosys could not optimize across module borders in that
run.

| Module | LUTs |
| --- | --- |
| Control registers | 526 |
| ALU | 479 |
| Pipeline control | 364 |
| GPIO | 250 |
| Timer | 193 |
| Bus and memories | 189 |
| UART | 184 |
| Decoder | 129 |
| Register file | 112 |
| Load/store unit | 92 |
| System info | 72 |
| Interrupt controller | 12 |
| Sum | 2,602 |
