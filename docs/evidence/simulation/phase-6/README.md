# Phase 6 evidence: complete system

- **Label:** Simulated
- **Commit:** `c79ff14`, from a clean clone
- **Machine:** Ubuntu 24.04, x86-64. Not yet run on the Mac.
- **Tools:** Verilator 5.054, xPack RISC-V GCC 15.2.0, Sail 0.13.1
- **Date:** December 27, 2026

| Criterion | Result | Command |
| --- | --- | --- |
| AC-3 | 225 of 225 tests pass, 222 of them counted, 117,272 comparisons ([results](regression-results.csv)) | `make test` |
| AC-4 | 10 of 10 injected bugs caught ([results](injected-bugs.csv)) | `make inject-bugs` |
| AC-5 | 488 of 490 lines of `rtl/` covered (99.6%) | `make coverage` |
| AC-1 | 46 of 46 official RISC-V tests pass | `make official` |

The three uncounted tests check the test infrastructure. The two uncovered lines are explained in the
[acceptance criteria](../../../acceptance-criteria.md#ac-5-coverage-method).

In an earlier run, bug 3 (JALR keeps bit 0) was missed. The instruction test was then corrected, and all 10
bugs were injected again for the result above.

## Program output

As received by the testbench's UART model:

- [Boot loader starting `hello`](loader-output.txt), `S-SOC-16`
- [Monitor session](monitor-output.txt), `S-SOC-17`
- [Self-test](selftest-output.txt), `S-SOC-15`

## Timer interrupt ending WFI

`stall` holds the processor in `WFI` until the interrupt arrives. `WFI` then completes, the next instruction
is replaced by the trap, and the handler starts after one empty cycle.

![Timer interrupt](timer-wakeup.svg)

Made with `make wave TEST=S-SOC-07` and `scripts/wave_svg.py`.

## Board tool on the simulated board

`scripts/board.py test` passed 18 of 18 tests against `make sim-board LOADER=1 SIM_CLK_HZ=50000000` at commit
`b94821d`. This checks the tool and the test programs, not any hardware.

## Clean clone

`make check` passed in a new clone of `b94821d` on the same Linux machine: 15 of 15 self-tests and 225 of 225
tests. This is the Linux part of AC-14. The Mac and Vivado parts are open.
