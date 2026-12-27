# Phase 2 evidence: macOS run

- **Label:** Simulated
- **Commit:** `92334a71308d`
- **Machine:** Apple silicon Mac, macOS 15.5
- **Run by:** the project owner, on their own machine
- **Reported:** December 26, 2026
- **Command:** `make check`

| Tool | Version |
| --- | --- |
| Homebrew | 7.0.22 |
| Verilator | 5.054 |
| RISC-V GCC | 15.2.0 |
| Python | 3.9.6 |

| Check | Result |
| --- | --- |
| Environment | 0 failures, 0 warnings |
| SystemVerilog lint | Passed |
| Infrastructure self-tests | 10 of 10 passed |
| Example tests | 3 of 3 passed |
| Firmware instruction check | 73 instructions, 0 unsupported |
| Final line | `All checks passed` |

This table is transcribed from the owner's report. The raw terminal log was not saved, and the report
does not give the versions of Make and Bash.
