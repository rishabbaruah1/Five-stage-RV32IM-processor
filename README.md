# rv32-soc

A 32-bit RISC-V system-on-chip for the Digilent Basys 3 FPGA board, with bare-metal firmware in C and
assembly.

**Status: Phase 3 of 9.** The test infrastructure works on macOS and Linux. The register file and ALU
pass their unit tests in simulation. The rest of the processor does not exist yet.

This README separates what is planned from what has been built and tested. The
[roadmap](docs/roadmap.md) lists every phase and its exit criteria.

## Planned hardware and software

- **Processor:** RV32I, two pipeline stages, machine mode only, written in SystemVerilog
- **Peripherals:** UART, GPIO, timer and interrupt controller on an APB bus
- **Memory:** 64 KiB dual-port block RAM and a 4 KiB boot ROM
- **Clock target:** 50 MHz on an Artix-7 XC7A35T
- **Firmware:** startup code, interrupt handlers and drivers, with no operating system

## Architecture

```text
              Planned design, single 50 MHz clock

   timer, software irq  +---------------------+  external irq
        +-------------->|     RV32I core      |<--------------+
        |               | fetch  |  execute   |               |
        |               +---+--------+--------+               |
        |                   |        |                        |
        |        fetch port |        | data port              |
        |                   |        v                        |
        |                   |   +-----------------+           |
        |                   |   | address decoder |           |
        |                   |   +--+-----------+--+           |
        |                   |      |           |              |
        |                   v      v           v              |
        |          +------------------+  +------------+       |
        |          | 64 KiB RAM       |  | APB bridge |       |
        |          | (code and data,  |  +-----+------+       |
        |          |  dual port)      |        |              |
        |          | 4 KiB boot ROM   |        |              |
        |          +------------------+        |              |
        |                                      |              |
        |   APB bus                            |              |
        |   ---+-----------+-----------+-------+---+--------- |
        |      |           |           |           |          |
        |  +---+---+   +---+---+   +---+---+  +----+-------+  |
        +--| timer |   | UART  |   | GPIO  |  | interrupt  |--+
           +-------+   +---+---+   +---+---+  | controller |
                           |           |      +--+------+--+
                           |  irq      |  irq    ^      ^
                           +-----------|---------+      |
                                       +----------------+
```

Instructions and data share one RAM. It has two ports, so a fetch and a data access can happen in the
same cycle.

### Instruction set

| Extension | Purpose |
| --- | --- |
| RV32I | Base integer instructions |
| Zicsr | Control registers, needed for traps and interrupts |
| Zifencei | Lets the boot loader run code it has just written |

There is no hardware multiply, compressed instruction, cache or branch prediction.

### Memory map

| Start | Size | Region |
| --- | --- | --- |
| `0x0000_1000` | 4 KiB | Boot ROM |
| `0x0200_0000` | 64 KiB | Timer and software interrupt |
| `0x1000_0000` | 4 KiB | UART |
| `0x1000_1000` | 4 KiB | GPIO |
| `0x1000_2000` | 4 KiB | Interrupt controller |
| `0x1000_3000` | 4 KiB | System information |
| `0x8000_0000` | 64 KiB | RAM |

Any other address raises an access fault. Address 0 is unmapped so that null pointers fault.

## Design decisions

| Choice | Alternative | Cost of the choice |
| --- | --- | --- |
| Original core | Integrate Ibex | More verification work |
| Two pipeline stages | Five stages | Lower maximum clock, but no forwarding logic |
| APB for peripherals | AXI4-Lite | A few extra cycles per register access |
| Traps on misaligned access | Hardware support | Software must align its data |
| One interrupt vector, no nesting | Vectored, nested interrupts | Longer worst-case response when handlers overlap |

[Architecture](docs/architecture.md) explains these in detail.

## Getting started

On an Apple silicon Mac:

```bash
xcode-select --install            # skip if already installed
brew install verilator
scripts/install_riscv_gcc.sh      # pinned RISC-V GCC, installed under ~/tools
make doctor                       # checks tools and versions
```

On Ubuntu 24.04, the only difference is that Verilator 5.054 must be
[built from source](https://verilator.org/guide/latest/install.html), because the packaged version is
older.

### Tests

```bash
make lint        # check all SystemVerilog, warnings are errors
make test        # run the regression suite
make selftest    # check that the test tools detect deliberate faults
make demo-fail   # show one deliberate failure; this command must fail
make wave TEST=INFRA-02   # save waveforms for one test or suite
make coverage    # report line coverage of rtl/
```

A test passes only if the simulation ends cleanly, prints one verdict and made at least one comparison.
Results are saved in `build/sim/results.csv` with the tool version and Git commit. The current tests
cover the register file (`U-RF`) and ALU (`U-ALU`). The `INFRA` tests use a small example counter and do
not count toward the 200-test criterion.

`make test TEST=U-ALU` runs one suite. Tests for an unfinished module can be marked pending; `make test`
skips and reports them.

### Firmware

```bash
make fw          # build the toolchain check and verify its instructions
```

This builds a small RV32I program with the project's compiler flags and memory layout, then checks that
every instruction in it, including library code, is one the core will support. It is a compiler check,
not the SoC firmware, and it has not run on any processor.

To run everything above except coverage and the deliberate failure:

```bash
make check
```

The FPGA build and programming commands will be added in Phases 7 and 8.

The commands above were run from a clean clone on Ubuntu 24.04. `make check` was also run on an Apple
silicon Mac with macOS 15.5. GitHub Actions has not run yet.

## Results

| Result | Status |
| --- | --- |
| Test infrastructure at the end of Phase 2 | 10 of 10 self-tests and 3 of 3 example tests pass on [Linux](docs/evidence/simulation/phase-2/README.md) and [macOS](docs/evidence/simulation/phase-2/macos-check.md) |
| Original tests counted toward the 200-test criterion | 16 of 16 written so far pass ([evidence](docs/evidence/simulation/phase-3/README.md)) |
| Official RISC-V tests | Not yet run |
| FPGA utilization and timing | Not yet run in Vivado; early size estimates for the [register file](docs/modules/regfile.md#size) and [ALU](docs/modules/alu.md#size) |
| Tests on physical hardware | Not yet run |

Placeholders, to be replaced only by real artifacts:

- *Simulation waveforms: Phase 3*
- *UART terminal output: Phase 6 in simulation, Phase 8 from the board*
- *Photograph of the programmed board: Phase 8*

## Documentation

- [Architecture](docs/architecture.md) and [peripheral registers](docs/registers.md)
- [Acceptance criteria](docs/acceptance-criteria.md) and [verification plan](docs/verification.md)
- [Module specifications](docs/modules/README.md)
- [Toolchain](docs/toolchain.md) and [roadmap](docs/roadmap.md)
- [Evidence](docs/evidence/README.md) and phase reviews: [Phase 1](docs/phase-reviews/phase-1.md),
  [Phase 2](docs/phase-reviews/phase-2.md)

## Authorship

The project owner approved the architecture and criteria and plans to write the modules listed under
[Modules to write by hand](docs/roadmap.md#modules-to-write-by-hand). The documents, test runner and
build scripts so far were written with AI assistance (Claude).

| Module | Implementation | Specification and tests | Status |
| --- | --- | --- | --- |
| Register file | AI-assisted | AI-assisted | 4 of 4 tests pass |
| ALU | AI-assisted | AI-assisted | 12 of 12 tests pass |

## License

[MIT](LICENSE). Tools and libraries from other projects are listed in [THIRD_PARTY.md](THIRD_PARTY.md).
