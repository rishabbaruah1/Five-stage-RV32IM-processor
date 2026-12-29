# Release evidence: complete system

- **Label:** Simulated
- **Commit:** `0fd2af6`, from a clean clone. Later commits do not change RTL, firmware or tests.
- **Machine:** Ubuntu 24.04, x86-64. Not yet run on the Mac with this version.
- **Tools:** Verilator 5.054, xPack RISC-V GCC 15.2.0, Sail 0.13.1, Yosys from OSS CAD Suite 2026-12-01
- **Date:** December 28, 2026

| Criterion | Result | Command |
| --- | --- | --- |
| AC-1 | 46 of 46 official RISC-V tests pass ([results](official-results.csv)) | `make official` |
| AC-3 | 225 of 225 tests pass, 222 of them counted, 117,772 comparisons ([results](regression-results.csv)) | `make test` |
| AC-4 | 10 of 10 injected bugs caught ([results](injected-bugs.csv)) | `make inject-bugs` |
| AC-5 | 494 of 496 lines of `rtl/` covered, 99.6% ([report](coverage.txt)) | `make coverage` |
| | 16 of 16 system tests pass on the synthesized netlist ([results](netlist-results.csv)) | `make gate-sim` |
| | 18 of 18 board tests pass on the simulated board | `make board-test` |
| | 35 of 35 self-tests of the test tools pass | `make selftest` |

The three uncounted tests check the test infrastructure. The two uncovered lines are explained in the
[acceptance criteria](../../../acceptance-criteria.md#ac-5-coverage-method).

## Netlist

`make gate-sim` maps the SoC to LUTs, carry chains and flip-flops with Yosys. The two memories stay RTL. The programs
execute the same number of instructions in the same number of cycles as on the RTL, for example 29,182,882
instructions in 51,525,077 cycles for `echo`. The run used the RTL and firmware of the commit above with
uncommitted changes in documents and scripts, which is why its results say `git_clean` = `False`.

## No change in speed

The timing fixes were not allowed to cost clock cycles. The [counts](instruction-counts.csv) of the seven benchmark
programs are identical to those [before the fixes](../phase-6/instruction-counts.csv).
