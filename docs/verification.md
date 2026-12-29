# Verification plan

This document describes the original two-stage baseline. See the [five-stage design](pipeline.md)
and [measurement protocol](measurements.md) for the extension.

Status: all suites exist and pass in simulation. Results are in the [evidence](evidence/simulation/release/README.md).

There are 222 original tests, 22 above the target. One test means one named, self-checking scenario with its own pass/fail result. The counting rules are in [acceptance-criteria.md](acceptance-criteria.md#ac-3-counting-tests).

| Suite | Level | What it proves | Tests |
| --- | --- | --- | --- |
| `U-ALU` | Unit | Each operation, corner values, random against a model | 12 |
| `U-DEC` | Unit | Immediate formats, illegal encodings | 10 |
| `U-RF` | Unit | Two reads and a write, x0, same-cycle access | 4 |
| `U-CSR` | Unit | Read, write, set, clear, fixed fields, counters | 14 |
| `U-LSU` | Unit | Byte lanes, sign extension, misalignment, wait cycles | 10 |
| `U-BUS` | Unit | Region edges, holes, error replies, APB protocol | 16 |
| `U-MEM` | Unit | Dual-port access, byte writes, ROM protection | 8 |
| `U-UART` | Unit | Framing, FIFOs, overrun, baud tolerance, false start bits | 24 |
| `U-GPIO` | Unit | Set and clear, direction, edges, same-cycle clear | 14 |
| `U-TMR` | Unit | Compare, 32-bit rollover, safe update order | 10 |
| `U-INTC` | Unit | Pending, enable, system info registers | 8 |
| `U-RST` | Unit | Reset release, synchronizer delay, random input phase | 6 |
| `I-ISA` | Core | One directed program per instruction, except `ECALL` and `EBREAK` | 38 |
| `I-TRAP` | Core | 12 exception and 12 interrupt scenarios | 24 |
| `S-SOC` | System | Compiled firmware using real drivers, traps and the loader | 22 |
| `S-BRD` | Board wrapper | Clock, reset and pin assignment of the Basys 3 design, through its pins only | 2 |
| **Total** |  |  | **222** |

Four results are reported separately and never added to the 222:

- The 46 applicable tests from the official [RISC-V architecture suite](https://github.com/riscv/riscv-arch-test). They are third-party, and their authors say they do not replace design verification.
- The system tests repeated on the board with `scripts/board.py test`.
- The system tests repeated on the netlist from Yosys with `make gate-sim`. This shows that synthesis and
  simulation read the RTL in the same way.
- The built-in self-test repeated on Vivado's netlist with `make netlist-sim`.

## Methods

- **Testbenches:** plain SystemVerilog with a reusable APB driver, a UART model and random tests against reference models. No UVM, because the design has one bus master and simple peripherals.
- **Assertions:** the load/store, bus and system testbenches check on every clock edge that a request stays stable until its reply and that APB phases are legal.
- **Unknown values:** Verilator has no X state, so tests run with randomized initial register and memory contents.
- **Test quality:** AC-4 injects 10 known bugs, such as a wrong sign extension or a swapped interrupt priority, and confirms that a test fails. `make inject-bugs` runs them from `tb/injected_bugs.json`.
- **Clock crossings:** simulation cannot show metastability. Evidence is the synchronizer structure, random-phase input tests, and Vivado's crossing report.
- **Tools:** `make selftest` gives the runner deliberate faults and runs `scripts/board.py` against a fake board that
  loses, changes or delays bytes. A tool that decides about passing must be seen failing.
- **Automation:** every push runs style checks, all tests on Linux and macOS, the official tests and the coverage limit.
  Bug injection, the board tool on the simulated board, place and route and the netlist simulation run weekly.
- **Results:** one Python runner writes `results.csv` with test ID, seed, status, cycles, tool version and Git commit. It returns an error on any failure.

## Labels for every reported number

| Label | Meaning | Example |
| --- | --- | --- |
| Estimated | Calculated or from Yosys, before implementation | Core of 1,200 to 1,800 LUTs |
| Simulated | Produced by a named test run | Interrupt latency in cycles |
| Routed with nextpnr | From an open-source place and route, not from Vivado | Highest clock |
| Tool-reported | From a saved post-route Vivado report | Setup slack at 20 ns |
| Physically measured | Observed on the board, with the method stated | Clock rate against a host PC |
