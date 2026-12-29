# Acceptance criteria

This document describes the original two-stage baseline. See the [five-stage design](pipeline.md)
and [measurement protocol](measurements.md) for the extension.

Approved on December 26, 2026. A criterion passes only when its evidence is committed under
[`evidence/`](evidence/README.md). Anything short of the pass condition is a fail.

| ID | Passes when | Evidence | Phase | Status |
| --- | --- | --- | --- | --- |
| AC-1 | All original instruction tests pass, plus 46 of 46 applicable official RISC-V tests | Simulated | 4 | [Pass](evidence/simulation/phase-4/README.md): 38 of 38 and 46 of 46 |
| AC-2 | All 9 exception and 3 interrupt causes set `mcause`, `mepc` and `mtval` correctly | Simulated | 4 | [Pass](evidence/simulation/phase-4/README.md): all 12 |
| AC-3 | One `make test` runs at least 200 distinct original tests with 0 failures and saves the results | Simulated | 6 | [Pass](evidence/simulation/release/README.md): 222 of 222 |
| AC-4 | 10 of 10 deliberately injected RTL bugs are caught | Simulated | 6 | [Pass](evidence/simulation/release/README.md): 10 of 10 |
| AC-5 | Line coverage of `rtl/` is at least 95%, and every gap is explained | Simulated | 6 | [Pass](evidence/simulation/release/README.md): 99.6% |
| AC-6 | Post-route setup, hold and pulse-width slack are all >= 0 at 20.000 ns, with 0 unconstrained internal paths | Tool-reported | 7 | Vivado run; report not included here |
| AC-7 | 0 unsafe clock crossings and 0 unexplained critical warnings | Tool-reported | 7 | Vivado run; report not included here |
| AC-8 | At most 5,200 LUTs, 6,240 flip-flops and 20.0 block RAM tiles after routing | Tool-reported | 7 | Vivado run; report not included here |
| AC-9 | The board clock is within 200 ppm of 50 MHz over 10 minutes | Physically measured | 8 | Board run; measurement not included here |
| AC-10 | Every system test that can run on the board passes 10 runs in a row | Physically measured | 8 | Board run; results not included here |
| AC-11 | A 1-hour UART echo at 115,200 baud has 0 byte errors and 0 timeouts | Physically measured | 8 | Board run; results not included here |
| AC-12 | 20 of 20 reconfigurations and 20 of 20 reset presses reach the boot message | Physically measured | 8 | Board run; results not included here |
| AC-13 | The first handler instruction starts within 8 cycles of a pending interrupt, with the bus idle | Simulated | 6 | [Pass](evidence/simulation/phase-4/README.md): 3 cycles |
| AC-14 | Using only the README, a clean clone builds simulation and firmware natively on an Apple silicon Mac and on Linux, and the bitstream on a supported x86-64 machine | Reproduced build | 9 | Open: [Linux passes](evidence/simulation/release/README.md) |

## AC-1: official tests

- **Suite:** [riscv-arch-test](https://github.com/riscv/riscv-arch-test) release 4.1.0, commit
  `6e8a45123f14cebfb3df151a0e7b849b4389b33b`.
- **Reference model:** RISC-V Sail 0.13.1, the version that release names.
- **List:** the 46 files are in
  [`tb/official/act-4.1.0-tests.txt`](../tb/official/act-4.1.0-tests.txt): 39 from `rv32i/I`,
  6 from `rv32i/Zicsr` and 1 from `rv32i/Zifencei`.
- **How it was chosen:** every test in the release whose required extensions are only I, Zicsr and
  Zifencei, and whose other parameters match this core.
- **Left out:** five tests in `rv32i/Misalign` (`lh`, `lhu`, `lw`, `sh`, `sw`). They require hardware
  support for misaligned loads and stores (`MISALIGNED_LDST: true`), and this core traps instead. Our
  own `I-TRAP` tests cover that trap. Other `rv32i` folders need extensions this core does not have.
- **Reported separately:** the release can also generate machine-mode suites named `ExceptionsSm` and
  `InterruptsSm`. `ExceptionsSm-00` fits this core and passes, but it does not change the 46.
  `InterruptsSm` was not attempted.

## AC-3: counting tests

A test counts once if all of these hold:

1. It has its own ID and a one-sentence purpose that no other test shares.
2. It checks a behavior or condition that no other counted test already checks.
3. It is self-checking and made at least one comparison.

These never add to the count: repeated runs, extra random seeds, repeats on the netlist or board,
official tests, tests of the test runner, and tests under `tb/infra/`. `tb/tests.json` marks each test
as counted or not. Tests marked `pending` wait for an unfinished module; they are skipped and never
count as passes. The runner rejects duplicate IDs and purposes, and prints both totals. Rule 2
needs human judgment, so it is checked in review.

## AC-4: injected bugs

`tb/injected_bugs.json` lists 10 bugs across the core, bus and peripherals. `make inject-bugs` applies each
one to a copy of the sources and runs the whole regression. A bug counts as caught only if the design still
builds and at least one test reports a failure; a timeout alone does not count.

## AC-5: coverage method

- **Tool:** Verilator line coverage, collected from the regression run and merged across all tests.
- **Formula:** covered lines / coverable lines, over `rtl/**/*.sv`. A coverable line is one that
  Verilator gives a coverage point. It is covered if any test executes it at least once.
- **Unbuilt files:** `make coverage` lists every `rtl/` file with no coverage points, so a module that no
  test compiles cannot silently raise the percentage.
- **Not included:** testbenches, `tb/infra/`, third-party code, and board files under `fpga/`. The
  board files contain vendor primitives that Verilator cannot simulate.
- **Exclusions inside `rtl/`:** only through `// verilator coverage_off`, and each one must be listed
  below. `make coverage` prints every exclusion it finds.
- **Limit of the metric:** line coverage shows that code ran, not that its result was checked. AC-4
  covers that gap.

| File and lines | Reason |
| --- | --- |
| None | No exclusions so far |

Coverage gaps that are explained instead of excluded:

| File and lines | Reason |
| --- | --- |
| `rtl/core/alu.sv`, `default` branch | Handles operation codes that are never sent, and exists to avoid a latch |
| `rtl/core/csr.sv`, empty `default` of the write `case` | Contains no statement |

`rv32_pkg.sv`, `soc_pkg.sv` and `soc_top.sv` contain only constants and module connections, so they have no
coverable lines.

## AC-8: block RAM units

The unit is Vivado's **Block RAM Tile** from `report_utilization`. One tile is one 36 Kb block
(`RAMB36E1`) or two 18 Kb blocks (`RAMB18E1`), so a single 18 Kb block counts as 0.5. The XC7A35T has
50 tiles, and the limit is 20.0. The report will also list the `RAMB36` and `RAMB18` counts.
LUT RAM is not block RAM; it counts toward the LUT limit.

## AC-6 to AC-8: what counts

Only Vivado's reports can pass these criteria. [`make route`](evidence/route/README.md) compares an open-source place
and route with the same clock and size limits. That is an early warning, and it does not change their status.

## AC-7: warnings

Accepted critical warnings must be listed here with a reason. `scripts/check_reports.py` fails on any.

## AC-9: clock measurement

- **Equipment:** Basys 3, its USB cable, and a computer with network time. No oscilloscope is needed.
- **What is measured:** `MTIME`, which increments once per system clock cycle.

1. Record the computer's offset from a network time server.
2. Ask the board for `MTIME` 20 times over UART. Note the computer's time before and after each
   request, and keep the exchange with the shortest round trip.
3. Repeat steps 1 and 2 at least 600 seconds later.
4. Frequency = change in `MTIME` / change in computer time, using the midpoint of each kept exchange.
5. Error bound = (both round-trip times / 2 + both network-time uncertainties) / elapsed time.

It passes only if the measured error plus the error bound is within 200 ppm (10 kHz). The log records
all raw samples. This measures average frequency, not jitter.

`scripts/board.py clock` performs these steps.

## AC-10: tests on the board

`scripts/board.py test --repeat 10` loads and runs 18 tests: the loader's error answers, the 12
self-checking programs of `fw/tests`, and `hello`, `selftest`, `crash`, `monitor` and `echo`. The other
system tests need a person or a testbench: `buttons`, `blink` and reset at random times (AC-12 covers reset).

## AC-11: UART soak record

`scripts/board.py soak` performs this test. The host sends a 64-byte block with known pseudo-random contents, waits for the echo, compares it, and
repeats for at least 3,600 seconds. A block times out after 1 second. The log must contain:

| Field | Pass condition |
| --- | --- |
| Duration, baud rate and seed | At least 3,600 s at 115,200 baud |
| Bytes sent by the host | Recorded |
| Bytes received by the host | Equal to bytes sent |
| Mismatched bytes | 0 |
| Block timeouts | 0 |
| UART overrun and framing error flags on the board | 0 |

## AC-13: interrupt latency

- **Start (cycle 0):** the first rising clock edge at which the interrupt's `mip` bit, its `mie` bit and
  `mstatus.MIE` are all 1.
- **End:** the first rising clock edge at which the instruction at the `mtvec` address is in the
  execute stage.
- **Latency:** the number of clock edges from start to end. It must be at most 8.
- **Conditions:** no load, store or bus access is in progress, the interrupted instruction takes one
  cycle, the core is not in `WFI`, and the handler is in RAM.
- **Method:** a testbench counter measures the external, software and timer interrupts separately. All
  three must pass.

Two related delays are outside this number and will be reported beside it: from an input pin or
peripheral event to `mip`, and the time software spends saving registers.
