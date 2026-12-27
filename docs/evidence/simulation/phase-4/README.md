# Phase 4 evidence: complete processor core

- **Label:** Simulated
- **Commit:** `7b9ee8b`
- **Machine:** Ubuntu 24.04, x86-64. Not yet run on the Mac.
- **Tools:** Verilator 5.054, xPack RISC-V GCC 15.2.0, Sail 0.13.1
- **Date:** December 27, 2026

| Result | Command |
| --- | --- |
| 115 of 115 tests pass, 112 of them counted ([results](regression-results.csv)) | `make test` |
| 46 of 46 official RISC-V tests pass ([results](official-results.csv)) | `make official` |
| `rtl/` line coverage 243 of 245 (99.2%) | `make coverage` |
| Longest interrupt latency 3 cycles, limit 8 | `make test TEST=I-TRAP-23` |

The official machine-mode test `ExceptionsSm-00` also passes. It is not one of the 46, and its source comes
from the suite's own generator, so `make official` does not run it.

![Interrupt entry](interrupt-entry.svg)

![MRET](mret.svg)

The diagrams were made with `make wave TEST=I-TRAP-13` and `scripts/wave_svg.py`. Those in
[`../phase-3`](../phase-3/README.md) come from `I-ISA-13` and `I-ISA-03`.
