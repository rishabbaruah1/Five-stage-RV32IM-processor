# Phase 2 evidence: test infrastructure

This page covers the Linux run. The [macOS run](macos-check.md) of `make check` also passed.

- **Label:** Simulated
- **Commit:** `771e82f`, from a clean clone
- **Machine:** Ubuntu 24.04, x86-64
- **Tools:** Verilator 5.054, xPack RISC-V GCC 15.2.0, Python 3.13.18
- **Date:** December 26, 2026

| File | Command | Exit code | Shows |
| --- | --- | --- | --- |
| [make-check.txt](make-check.txt) | `make check` | 0 | Tools found, lint clean, 10 of 10 self-tests and 3 of 3 regression tests pass |
| [regression-results.csv](regression-results.csv) | `make test` | 0 | Per-test results with tool version and commit |
| [make-demo-fail.txt](make-demo-fail.txt) | `make demo-fail` | 2 | A counter with an injected bug is reported as a failure |

Make returns 2 when a command it runs fails; the test runner itself returned 1. The logs are unedited
except that home and clone folder paths were shortened.

These results are about the test tools. No SoC hardware was simulated, because none exists yet.
GitHub Actions has not run.
