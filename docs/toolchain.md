# Toolchain

The primary development machine is an Apple silicon Mac on macOS 15.5. Linux is the second platform.

| Job | Tool | Version | Where it runs | First needed |
| --- | --- | --- | --- | --- |
| Simulation and lint | [Verilator](https://github.com/verilator/verilator) | 5.054 | Mac, Linux | Phase 2 |
| Firmware compiler | [xPack GNU RISC-V GCC](https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack) | 15.2.0-1 | Mac, Linux | Phase 2 |
| Scripts | Python 3, standard library only | 3.9 or newer | Mac, Linux | Phase 2 |
| Waveforms | Surfer | Latest | Mac, Linux | Phase 3 |
| Host side of the board tests | `scripts/board.py`, standard library only | Python 3.9 or newer | Mac, Linux | Phase 8 |
| Official test reference model | RISC-V Sail | 0.13.1 | Mac, Linux | Phase 4 |
| Size estimates (optional) | Yosys and sv2v, `fpga/estimate.sh` | OSS CAD Suite 2026-12-01, 0.0.13 | Mac, Linux | Phase 3 |
| Place and route without Vivado | Yosys, nextpnr and Project X-Ray, `scripts/install_open_fpga.sh` | Commits in `versions.env` | x86-64 Linux | Phase 7 |
| Style checks | Ruff, clang-format, ShellCheck, Verible, actionlint | `requirements-dev.txt`, `versions.env` | Mac, Linux | Release |
| Synthesis, timing, bitstream | Vivado ML Standard | 2025.2 | x86-64 Linux or Windows | Phase 5 |
| Board programming | [openFPGALoader](https://github.com/trabucayre/openFPGALoader) | 1.2.0 | Mac | Phase 8 |

## Why these versions

- **GCC 15:** the official test suite needs GCC 15 or newer, and Ubuntu 24.04 ships 13.2. The xPack
  build is the same release on macOS and Linux and includes the plain RV32I support library.
- **Verilator:** Homebrew installs its newest release and cannot easily pin an older one. The project
  therefore reports a version difference as a warning instead of stopping.
  Lint, simulation and firmware checks also pass on 5.020, but coverage collection does not work there.
- **Vivado 2025.2:** the free tier of 2026.1 limits simulation and debug and needs yearly license renewal.

## Vivado machine

The choice is still open. A supported x86-64 machine comes first, then low cost:
a university lab or borrowed PC, then a Linux cloud machine rented by the hour. Containers that run
Vivado on a Mac exist, but AMD does not support them, so they will not be used for final results.
