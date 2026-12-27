# rv32-soc

A 32-bit RISC-V system-on-chip for the Digilent Basys 3 FPGA board, with bare-metal firmware in C and
assembly. The processor, bus and peripherals are written from scratch in SystemVerilog.

**Status: complete in simulation, not yet run on an FPGA.** All 222 original tests and the 46 applicable
official RISC-V tests pass. The Basys 3 design, constraints and Vivado scripts are written, but nothing has
been built in Vivado or measured on a board. The [roadmap](docs/roadmap.md) shows what remains.

| | |
| --- | --- |
| Processor | RV32I with Zicsr and Zifencei, two pipeline stages, machine mode, precise traps |
| Memory | 64 KiB dual-port RAM, 4 KiB boot ROM |
| Peripherals | UART with FIFOs, 32-bit GPIO, 64-bit timer, interrupt controller, on an APB bus |
| Firmware | Boot loader with CRC-32, startup code, trap handling, drivers, six applications |
| Target | Artix-7 XC7A35T, single 50 MHz clock |

## See it run

The processor executing a short loop, cycle by cycle, drawn from a simulation trace. Orange marks the
instruction that is discarded after a taken branch, and a load or store makes both stages wait:

![Pipeline animation](docs/media/pipeline.gif)

The boot loader and monitor on the simulated board. The text and LED states are recorded; the board is a
drawing:

![Session with the simulated board](docs/media/serial-session.gif)

[Overview video](docs/media/overview.mp4), 90 seconds, no sound.

## Architecture

![Block diagram of the SoC](docs/media/soc-block-diagram.svg)

<details>
<summary>The same diagram as text</summary>

```text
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

</details>

Instructions and data share one RAM. It has two ports, so a fetch and a data access can happen in the
same cycle.

![Datapath of the processor](docs/media/pipeline-datapath.svg)

| Instruction | Cycles |
| --- | --- |
| Arithmetic, control register, untaken branch | 1 |
| Taken branch, jump, trap, load or store to memory | 2 |
| Load or store to a peripheral | 4 |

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
[Registers](docs/registers.md) lists every register.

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
make check                        # lint, all tests and firmware, about 2 to 5 minutes
```

On Ubuntu 24.04, Verilator 5.054 must be
[built from source](https://verilator.org/guide/latest/install.html), because the packaged version is
older. Everything else is the same.

### Tests

```bash
make test                  # all 222 counted tests and 3 infrastructure tests
make test TEST=S-SOC       # one suite, or one test such as S-SOC-16
make wave TEST=S-SOC-13    # save its waveform as a VCD file
make coverage              # line coverage of rtl/
make inject-bugs           # check that the tests catch 10 deliberate RTL bugs
scripts/install_official.sh && make official   # the 46 official RISC-V tests
```

A test passes only if the simulation ends cleanly, prints one verdict and made at least one comparison.
Results are saved in `build/sim/results.csv` with the tool version and Git commit.

### Try the firmware without a board

```bash
make sim-board PROGRAM=monitor     # prints the name of a serial port
screen /dev/ttys004 115200         # in a second terminal, with that name
```

The monitor reads and writes memory and registers. Type `h` for its commands.

### FPGA

These steps have not been run yet. [Board guide](docs/board-guide.md) explains them.

```bash
make bitstream PROGRAM=monitor     # Vivado 2025.2 on x86-64 Linux or Windows
make program                       # openFPGALoader, from the Mac
scripts/board.py test              # load and run the system tests on the board
```

## Results

| Result | Value | Label |
| --- | --- | --- |
| Original tests | [222 of 222 pass](docs/evidence/simulation/phase-6/README.md) | Simulated |
| Official RISC-V tests | [46 of 46 pass](docs/evidence/simulation/phase-4/README.md) | Simulated |
| Deliberate RTL bugs caught | [10 of 10](docs/evidence/simulation/phase-6/README.md) | Simulated |
| Line coverage of `rtl/` | [99.6%](docs/evidence/simulation/phase-6/README.md) | Simulated |
| Cycles per instruction in firmware | [1.59 to 1.83](docs/results.md#speed) | Simulated |
| Interrupt latency, bus idle | [3 cycles](docs/evidence/simulation/phase-4/README.md) | Simulated |
| Size | [About 2,400 LUTs, 1,000 flip-flops, 17 block RAMs](docs/phase-reviews/phase-7.md#size-estimate) | Estimated with Yosys |
| Timing at 50 MHz | Not yet run in Vivado | |
| Physical board | Not yet run | |

![Tests by area](docs/media/tests-by-area.svg)

![Injected bugs](docs/media/injected-bugs.svg)

[Results in detail](docs/results.md) has the remaining charts and the data behind them.

Placeholders, to be replaced only by real artifacts: *Vivado timing and utilization report*, *UART output
from the board*, *photograph and video of the running board*.

## Repository

| Folder | Contents |
| --- | --- |
| `rtl/` | Core, peripherals and SoC, without FPGA-specific parts |
| `fw/` | Boot ROM, driver library, applications, firmware tests |
| `tb/` | Testbenches; `tests.json` lists every test |
| `fpga/` | Basys 3 wrapper, constraints, Vivado scripts |
| `scripts/` | Test runner, coverage, board tool |
| `docs/` | Design documents, [evidence](docs/evidence/README.md), [phase reviews](docs/phase-reviews) |

Start with the [study guide](docs/study-guide.md) to read the code in a useful order. The
[acceptance criteria](docs/acceptance-criteria.md) define when the project counts as finished.

## Authorship

The RTL, firmware, tests, scripts and documents were written by an AI assistant (Claude) at the project
owner's direction. The owner set the requirements, approved the architecture and acceptance criteria, and
runs the macOS, Vivado and hardware checks. No third-party RTL is used.

## License

[MIT](LICENSE). Tools, libraries and adapted files from other projects are listed in
[THIRD_PARTY.md](THIRD_PARTY.md).
