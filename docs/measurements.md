# Measuring the two implementations

## Procedure

From a checkout with RISC-V GCC 15.2.0, Python and Verilator on PATH, run
`make bench` for the feature comparison and `make bench-long` for the two
600-iteration inputs. `make bench-bypass` builds the extra stall experiment.
The [runner](../benchmarks/run.py) checks the vendored EEMBC files against
`coremark.md5`. The RV32 port uses stack allocation, a 2,000-byte total data
size, one context and GCC `-O2`. The compiler flags appear in every program log.
No host timing is used to compute processor performance.

Each ISA and seed pair is compiled once, and the simulators load the same bytes.
The SHA-256 in each CSV identifies that invocation's ELF. GCC can give the startup
object a different temporary name in the symbol table between builds. Compare
loadable binaries across invocations. The same RAM testbench supplies synchronous
instructions and a registered data response with no additional random waits.
The benchmark uses the core model, bypassing the boot loader and APB.
Data and instructions lie within the SoC RAM window.

Two writes to the testbench-only address `0xf000001c` delimit measurement.
The testbench counts active cycles and architectural retirements between the markers.
The guest reads `mcycle` just inside them. Its 600-iteration runs report six fewer
cycles. Use the marker counts consistently for CPI and IPC. The port divides ticks
by a nominal 50,000,000 using integer arithmetic, so the printed seconds and
iterations per second are truncated. Each long run reached the program's validation
message. No score is submitted or certified. The pipeline missed the 50 MHz FPGA target.

## Identical RV32I programs

[Long counters and ELF identifiers](evidence/expansion/long/runs.csv) and
[the four console logs](evidence/expansion/long) come from Verilator.

| Input | Core | Cycles | Instructions | CPI | IPC | Final CRC |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Performance | Two stages | 570,616,562 | 439,355,889 | 1.29876 | 0.76997 | bd59 |
| Performance | Five stages | 507,486,962 | 439,355,889 | 1.15507 | 0.86575 | bd59 |
| Validation | Two stages | 610,558,836 | 471,206,712 | 1.29573 | 0.77176 | b8a0 |
| Validation | Five stages | 541,156,188 | 471,206,712 | 1.14845 | 0.87074 | b8a0 |

The five-stage core saved 11.06% and 11.37% of cycles respectively. For the
performance input, issuing a fetch without a backing read occurred 396,949,627
times out of 483,012,123, a hit rate of 82.18% and a miss or bypass rate of
17.82%. This includes speculative work. RAM loads hit 17,128,225 times out of
33,001,807, a hit rate of 51.90% and a miss rate of 48.10%. Correct conditional
directions numbered 91,103,786 out of 118,862,387, or 76.65%. Stores, jumps and
MMIO do not enter the corresponding denominators. Zero baseline event counts mean
those counters are absent.

Runtime also depends on clock period. Matching the two-stage system at 50 MHz on
that identical RV32I image would require about 44.47 MHz with the measured pipeline
cycle count. Neither routed pipeline image reaches that estimate. This is a
break-even calculation, not a measured board speedup.

## Feature isolation

[Short counters](evidence/expansion/runs.csv) use two iterations on the performance
input below. The warning about a short run in [stdout](evidence/expansion/workload-output.txt)
is expected. The harness checks each reference kernel CRC and requires matching final
CRCs across modes. These short runs are for comparison only.

| Mode | ISA | Cycles | Reading |
| --- | --- | ---: | --- |
| ref | I | 1,902,099 | Original two stages |
| plain | I | 1,902,099 | Five stages alone saved no cycles |
| ic | I | 1,902,099 | 1,459,256 backing reads suppressed, unchanged latency |
| cache | I | 1,845,013 | 57,086 D hits removed exactly 57,086 waits |
| pipe | I | 1,691,706 | Predictor saved another 153,307 cycles |
| pipe-relaxed | I | 1,733,172 | [Waiting for WB](evidence/expansion/bypass-runs.csv) cost 41,466 cycles |
| plain | IM | 810,251 | M instructions replace software routines |
| pipe | IM | 703,351 | 579,442 instructions, final CRC 72be |

With both caches enabled, correct conditional predictions increased from 150,343
to 303,650 out of 396,205. The difference equals the cycle reduction because a
direction miss incurs one bubble here. The M comparison uses a distinct executable
and cannot isolate pipeline depth. The IM result also depends on the workload's
frequency of arithmetic library calls.

## Reproducing the trace

```bash
make programs
python3 scripts/pipe.py pipe --wave --test P-EX-01
python3 scripts/wave_svg.py build/pipe-wave/P-EX-01.seed1.vcd build/load.svg \
  clk dut.ex_pc:hex dut.mem_pc:hex dmem_req dmem_ready dut.hold_mem dut.retire dut.recover \
  --from 120 --to 520 --title 'Five-stage core | Dependent accesses with random wait states'
```

The trace is a simulation with up to five extra wait cycles. A high request before
ready holds the memory instruction. A stable EX PC during this interval is expected.
For interrupt entry, [I-TRAP-23](evidence/expansion/irq.txt) found three cycles
from enabled pending interrupt to handler EX with an idle bus. Division, device waits
and a sleeping core can change latency. This is not a worst-case guarantee.
