# Roadmap

Each phase ends only when its exit criteria pass. Phases 2 to 4 need only the Mac, Phase 5 adds Vivado, and Phase 8 adds the board.

| Phase | Deliverables | Exit criteria | Planned tests, cumulative |
| --- | --- | --- | --- |
| 1. Architecture | This spec | Open decisions signed off | 0 |
| 2. Skeleton | Repository, test runner, CI, version check, firmware build | One example test passes on the Mac and in CI, a deliberately broken one fails, and a small RV32I program builds | 0 |
| 3. Core datapath | ALU, decoder, register file, load/store, fetch | `U-ALU`, `U-DEC`, `U-RF`, `U-LSU`, `I-ISA` pass, plus the 39 official I tests | 74 |
| 4. Traps | CSRs, exceptions, interrupts | `U-CSR` and `I-TRAP` pass, plus all 46 official tests; AC-1 and AC-2 | 112 |
| 5. Bus and peripherals | Decoder, APB bridge, memories, all peripherals | The seven bus, memory, peripheral and reset suites pass; a trial Vivado build checks size and timing early | 198 |
| 6. System and firmware | Loader, drivers, applications, full SoC simulation | `S-SOC` passes; AC-3, AC-4, AC-5, AC-13 | 218 |
| 7. FPGA implementation | Constraints, post-route reports, post-synthesis simulation | AC-6, AC-7, AC-8 | 218 |
| 8. Hardware validation | Board regression, clock check, soak and reset tests | AC-9 to AC-12 | 218 |
| 9. Release | README and final documentation | AC-14; every claim traced to evidence | 218 |

No Vivado work happens before Phase 5, so the Phase 5 trial build is the first real check of size and
timing.

## Modules to write by hand

The project owner writes these modules. Their tests are written separately, so each design is checked
against an independent reading of the spec.

| Module | Phase | Must pass | What it teaches |
| --- | --- | --- | --- |
| Register file | 3 | `U-RF`, 4 tests | Clocked writes, asynchronous reads, the x0 rule |
| ALU | 3 | `U-ALU`, 12 tests | Signed and unsigned compare, shifts, combinational logic |
| Interrupt cause and priority (stretch) | 4 | Its share of `I-TRAP` | Precise traps |
| Synchronizer and reset | 5 | `U-RST`, 6 tests | Metastability and safe reset release |
| Timer | 5 | `U-TMR`, 10 tests | Bus registers, 64-bit values on a 32-bit bus, interrupts |
| UART transmitter | 5 | Its share of `U-UART` | State machines, baud timing, FIFO handshakes |
| Startup loops and timer driver | 6 | Their share of `S-SOC` | Linker symbols, `volatile`, C and assembly together |

For each one:

1. The interface, required behavior and failing tests come first.
2. The owner writes the module and runs the tests.
3. A code review comments on correctness, synthesis and style, without rewriting the module.
4. The owner fixes it, explains it in their own words, and commits it.

The README lists who wrote each module and where AI assistance was used.

## Risks

| Risk | Effect | Response |
| --- | --- | --- |
| Trap or stall bug survives directed tests | Rare firmware crashes | Official tests, assertions, fault injection; Ibex fallback after Phase 4 |
| Fetch-to-branch path misses 20 ns | AC-6 fails | Trial synthesis in Phase 5, then register the branch decision |
| Same-cycle fetch and store to one RAM address | Undefined fetch data | Choose the RAM's read-first mode; confirm against AMD's memory guide in Phase 3 |
| Official tests need more than 64 KiB | They will not load | Enlarge RAM in simulation only, and state it in the results |
| No supported Vivado machine is available, or licensing changes | No timing results or bitstream | Pin 2025.2, keep the installer, and use a lab PC or cloud Linux machine |
| Stray write corrupts code in RAM | Hard-to-trace crash | Accepted for version 1; there is no memory protection |

Starting point: development is on an Apple silicon Mac, and there is no FPGA board or Vivado install yet.

**Out of scope for version 1:** DRAM, caches, JTAG debugging, SPI, I2C, PWM, a second timer, and any operating system.
