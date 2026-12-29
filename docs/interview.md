# Interview preparation

## A one-minute walkthrough

Start with the design question. Can a five-stage processor beat a simple two-stage
processor on a small FPGA? Use the same ELF, memory model and compiler to separate
instruction count from CPI. Both retired 439.36 million instructions. Cycle count
fell 11.06%, but the long bypass path prevented the five-stage version from meeting
50 MHz. Show the timing report, explain the additional stall and point to the
passing 40 MHz route. Finish by identifying what has been measured in simulation,
what tools estimated and what still requires a physical measurement.

## Design review questions

**Why keep the two-stage CPU?** A synchronous fetch overlaps a combined execute
stage. An ALU operation can complete every cycle. Its short control path and lack
of bypass logic make a useful reference. A deeper pipeline does not guarantee
higher clock frequency or lower CPI. Show the identical plain-mode cycle counts.

**Where can a data hazard hide?** Follow a load, an independent writeback and an
ADD consuming both. MEM has priority over WB. During a long wait, capture the
older forwarded operand before WB empties. Never forward a write to x0. In the
late bypass experiment a consumer waits for load or CSR writeback. False stalls
are possible when an immediate contains a matching register number.

**How do you prevent wrong-path stores?** Resolve a direction mismatch in EX and
clear the younger valid bit. MEM alone can start a transfer. A trap in MEM is older
than a branch in EX, so its handler target wins. An already accepted APB operation
must complete before servicing an interrupt. Retrying a FIFO read could drop a byte.

**Why 33-bit multiplication?** A zero or sign bit at the top converts each 32-bit
operand into the correct signed value for the high-half operations. The low half
is independent of signed interpretation. Contrast the four mapped DSP blocks with
a shift-and-add implementation. For division, explain the trial remainder and why
the dividend dictates the sign of REM. Demonstrate zero divisor and INT_MIN / −1.

**Why did the instruction cache save no cycles?** The underlying instruction RAM
already returns in one cycle. A hit replaces that read at identical latency. The
hit count shows avoided transactions. Power savings would require a separate
activity-based comparison. The D-cache avoids a wait on a successful RAM load.
Stores invalidate an index and MMIO never hits.

**How can a fence still return old code?** The old valid vector can feed a
combinational lookup on the same edge as invalidation. Force the first fetch to
memory, suppress stale fills and discard younger instructions. See P-EX-03 and the
FENCE.I mutation. Discuss the extra mechanisms a DMA master would require.

**Why predict in ID?** The immediate target is available there without a BTB.
A direction miss costs one younger instruction. A 64-entry counter table aliases
branches sharing PC bits 7 through 2. Compare accuracy and cycles with both caches
held constant. A branch target buffer would need tags and invalidation rules.

**How do the CSR and interrupt paths work?** Explain MIE, MPIE and the local
enables. On a trap, save the interrupted or faulting PC, cause and trap value.
Show why an exception handler must decide whether to retry or advance MEPC.
Three cycles describes one idle-bus entry test. It cannot bound a pending request
with unbounded bus backpressure.

**How does firmware start?** Trace reset into ROM, the switch-selected path,
length and CRC checks, RAM entry, stack initialization, BSS clearing and trap
entry. Compare a polling echo with the timer-driven button application. Show how
the FreeRTOS worker blocks for two ticks while the higher-priority monitor checks
progress every five. The demo checks scheduling and time, not broad RTOS compatibility.

**Why APB?** Sketch SETUP and ACCESS on the waveform. Hold address and write data
stable across waits and return an error for unmapped or invalid transactions.
Explain byte enables and sign extension in the LSU. For an AXI peripheral bridge
you would have to join independent address and data channels and test backpressure.

**What do the tests miss?** The architecture suite checks selected programs.
Spike compares the generated executions, including the memory effects, up to a sentinel.
One counterexample is enough to disprove an assertion. Line coverage does not measure
whether every combination occurred. Local SAT proofs cannot establish whole-core
equivalence. Pick one mutation and show the exact diagnostic that caught it.

**How would you debug a board that prints garbage?** Start with the actual image
digest, UART port, 115200 8N1 settings, reset, MMCM lock, clock frequency register
and divisor. Check the TX waveform. A doubled baud rate often points to a clock
parameter mismatch. Use a known monitor image before debugging the application.

**What limits FPGA timing?** Trace the tag lookup, data selection, EX operand and
redirect path into the memory enable. The 50 MHz constraint allows 20 ns. Additional
stalls shorten the combinational dependency. Compare equal seeds and review both
setup and hold after routing. A single seed does not establish the device limit.

**What changed in physical design?** Yosys mapped logic to high-density cells.
OpenROAD inserted the power grid, placed cells, synthesized the clock tree, routed
and extracted parasitics. Larger equivalent gates restored electrical margin on
four nets per block. Explain why increasing drive also increases input capacitance,
why to re-extract after routing, and why LVS alone cannot establish functional
equivalence to the original RTL.

**What remains before tapeout?** Memory macros, pads, ESD, power intent, DFT,
clock and reset integration, multi-corner timing, activity-based power, full
process checks and a qualified sign-off flow. Neither layout is a packaged chip.

## Evidence to bring

1. [Memory-stall trace](evidence/expansion/load.svg) and [mutant diagnostics](evidence/expansion/mutations.txt).
2. [Same-ELF counters](evidence/expansion/long/runs.csv) and [FPGA variants](evidence/expansion/fpga).
3. [Pre-resize STA](evidence/sky130/pre-resize/6_finish.rpt), [final STA](evidence/sky130/6_finish.rpt)
   and [post-route checks](evidence/sky130/check.txt).
4. A physical demonstration only after repeating the [board procedure](board-guide.md).
