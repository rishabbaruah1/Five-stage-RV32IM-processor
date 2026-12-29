# Roadmap

| Phase | State |
| --- | --- |
| 1 to 4, 6 | Complete in simulation |
| 5 | Complete in simulation. The early size and timing check was done with open-source tools instead of Vivado |
| 7 | Placed and routed at 50 MHz with open-source tools. The Vivado build for AC-6 to AC-8 is open |
| 8 | Board tool written and tested against the simulated SoC. No board yet |
| 9 | Open until AC-14 is checked with the final version |

Each phase ends only when its exit criteria pass. Phases 2 to 4 need only the Mac, Phase 5 adds Vivado, and Phase 8 adds the board.

| Phase | Deliverables | Exit criteria | Planned tests, cumulative |
| --- | --- | --- | --- |
| 1. Architecture | This spec | Open decisions signed off | 0 |
| 2. Skeleton | Repository, test runner, CI, version check, firmware build | One example test passes on the Mac and in CI, a deliberately broken one fails, and a small RV32I program builds | 0 |
| 3. Core datapath | ALU, decoder, register file, load/store, fetch | `U-ALU`, `U-DEC`, `U-RF`, `U-LSU`, `I-ISA` pass, plus the 39 official I tests | 74 |
| 4. Traps | CSRs, exceptions, interrupts | `U-CSR` and `I-TRAP` pass, plus all 46 official tests; AC-1 and AC-2 | 112 |
| 5. Bus and peripherals | Decoder, APB bridge, memories, all peripherals | The seven bus, memory, peripheral and reset suites pass; a trial Vivado build checks size and timing early | 198 |
| 6. System and firmware | Loader, drivers, applications, full SoC simulation | `S-SOC` passes; AC-3, AC-4, AC-5, AC-13 | 220 |
| 7. FPGA implementation | Constraints, post-route reports, post-synthesis simulation | AC-6, AC-7, AC-8 | 222 |
| 8. Hardware validation | Board regression, clock check, soak and reset tests | AC-9 to AC-12 | 222 |
| 9. Release | README and final documentation | AC-14; every claim traced to evidence | 222 |

No Vivado work happens before Phase 5, so the Phase 5 trial build is the first real check of size and
timing.

The system suite grew from 20 to 22 tests, and Phase 7 added two for the board wrapper, so the total is 222
instead of the planned 218.

## Development workflow

On December 27, 2026 the project owner asked for a complete reference implementation to study, instead of
writing selected modules by hand. All modules are therefore written with AI assistance (Claude). The
project owner sets the goals, approves the architecture and criteria, and runs the checks that need a Mac,
Vivado or the board.

## Risks

| Risk | Effect | Response |
| --- | --- | --- |
| Trap or stall bug survives directed tests | Rare firmware crashes | Official tests, assertions, fault injection; Ibex fallback after Phase 4 |
| Fetch-to-branch path misses 20 ns | AC-6 fails | Happened in the first place and route, and [was fixed](phase-reviews/phase-7.md#timing-closure) without extra cycles. The branch decision can still be registered if Vivado disagrees |
| Same-cycle fetch and store to one RAM address | Undefined fetch data | Choose the RAM's read-first mode; `fence.i` is required before running new code, so the case does not occur in correct software |
| Official tests need more than 64 KiB | They will not load | Enlarge RAM in simulation only, and state it in the results |
| No supported Vivado machine is available, or licensing changes | No timing results or bitstream | Pin 2025.2, keep the installer, and use a lab PC or cloud Linux machine |
| Stray write corrupts code in RAM | Hard-to-trace crash | Accepted for version 1; there is no memory protection |

Starting point: development is on an Apple silicon Mac, and there is no FPGA board or Vivado install yet.

**Out of scope for version 1:** DRAM, caches, JTAG debugging, SPI, I2C, PWM, a second timer, and any operating system.
