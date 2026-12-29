# RISC-V Processor & SoC — FPGA-to-ASIC Implementation

Two original in-order RISC-V cores share a SystemVerilog SoC and a bare-metal C and
assembly firmware stack. The two-stage RV32I implementation is the reference. The
five-stage RV32IM implementation tests how forwarding, caching and branch prediction
affect the same programs. The FPGA target is a Digilent Basys 3. The ASIC flow uses
the two-stage design and SKY130 high-density cells.

**Main result.** With an identical RV32I CoreMark image, the five-stage implementation
retired 439,355,889 instructions in 11.06% fewer simulated cycles. Forwarding a load
in its completion cycle created a long FPGA path. Waiting for writeback on load and
CSR dependencies raised the routed frequency estimate from 32.04 to 40.61 MHz in
the same 50 MHz experiment. Both missed timing. The revised implementation passed
a separate 40 MHz route, while the smaller two-stage system passed at 50 MHz.

[Design notes](docs/pipeline.md) · [Verification](#verification) ·
[Measurements](docs/measurements.md) · [Board guide](docs/board-guide.md) ·
[Physical design](docs/physical-design.md) · [Interview guide](docs/interview.md) · [Résumé bullets](docs/resume.md)

## System

```mermaid
flowchart TD
    CPU["Two-stage RV32I or five-stage RV32IM"] -->|"Fetch"| IM["Synchronous instruction port"]
    CPU -->|"Load or store"| DB["Address decoder and data handshake"]
    IM --> ROM["4 KiB boot ROM"]
    IM --> RAM["64 KiB dual-port RAM"]
    DB --> RAM
    DB --> ROM
    DB --> APB["APB bridge"]
    APB --> IO["UART with FIFOs and GPIO"]
    APB --> TIMER["64-bit timer and software interrupt"]
    APB --> IRQ["Interrupt controller"]
    APB --> INFO["System information"]
    IO --> IRQ
    IRQ --> CPU
    TIMER --> CPU
```

Both cores implement RV32I integer arithmetic, comparisons, shifts, branches, jumps,
byte/halfword/word memory operations, FENCE, ECALL and EBREAK. Both include Zicsr,
Zifencei, machine-mode traps, MRET, WFI, a direct trap vector, cycle and retirement
counters, and software, timer and external interrupts. The five-stage core adds
MUL, MULH, MULHSU, MULHU, DIV, DIVU, REM and REMU. There is no compressed ISA,
floating point, supervisor mode, MMU or debug module.

### Five-stage pipeline

```mermaid
flowchart LR
    F["IF · PC and I-cache"] --> D["ID · Decode and predict"]
    D --> X["EX · ALU and M unit"]
    X --> M["MEM · LSU, D-cache, CSRs"]
    M --> W["WB · Register write"]
    M -->|"Forward or stall"| X
    W -->|"Bypass"| X
    W -->|"Read bypass"| D
    X -->|"Branch correction"| F
    M -->|"Trap, return or fence"| F
```

MEM commits instructions in order. A waiting transfer holds younger instructions.
The multiplier uses a signed 33 × 33 product. Division uses 32 restoring iterations
for nonzero divisors. Each direct-mapped cache holds 64 words. Stores reach RAM
and invalidate the indexed data line. MMIO is uncached. A 64-entry table of
two-bit counters predicts conditional branches in ID. [Signal-level walkthrough](docs/pipeline.md).

APB fits a single outstanding peripheral transaction. AXI4-Lite would require extra
channel state. AXI4 bursts would have more value with external memory or multiword
cache lines. Misaligned accesses trap before a request. The boot loader verifies
a CRC-32 before running downloaded firmware.

| Start | Size | Region |
| --- | ---: | --- |
| `0x00001000` | 4 KiB | Boot ROM |
| `0x02000000` | 64 KiB | Timer and software interrupt |
| `0x10000000` | 4 KiB | UART |
| `0x10001000` | 4 KiB | GPIO |
| `0x10002000` | 4 KiB | Interrupt controller |
| `0x10003000` | 4 KiB | System information |
| `0x80000000` | 64 KiB | RAM |

Other addresses fault. See the [register map](docs/registers.md) and
[baseline architecture](docs/architecture.md). Firmware includes startup, linker
scripts, trap handlers, drivers, a monitor, hello, LED counter, button debounce,
echo and self-test. The [FreeRTOS demo](fw/rtos/demo.c) uses the upstream
RISC-V port, a 1 kHz tick and two tasks in a 50 MHz simulation.

## Verification

| Check | Evidence | Scope |
| --- | --- | --- |
| Original regression | [225/225](docs/evidence/expansion/baseline.csv) | 222 counted self-checking cases and three infrastructure cases |
| Five-stage regression | [88/88](docs/evidence/expansion/pipeline.csv) | 62 inherited processor, 21 SoC, two wrapper and three new pipeline cases |
| RISC-V ACT 4.1.0 against Sail | [46/46 I](docs/evidence/expansion/baseline-official.csv), [54/54 IM](docs/evidence/expansion/pipeline-official.csv) | Applicable I, CSR, instruction fence and M programs |
| Late bypass experiment | [88/88](docs/evidence/expansion/bypass.csv), [54/54 ACT](docs/evidence/expansion/bypass-official.csv) | Additional configuration, shared tests |
| Spike differential | [80 runs](docs/evidence/expansion/spike-memory.txt) and [32 bypass runs](docs/evidence/expansion/spike-bypass.txt) | 106,770 retirement comparisons including register and memory effects over 32 generated programs |
| Formal | [ALU](docs/evidence/expansion/alu-proof.txt), [storage](docs/evidence/expansion/storage-proof.txt) | Ten riscv-formal instruction models and local SAT properties |
| Line coverage | [99.6% baseline](docs/evidence/simulation/release/README.md), [108/108 pipeline](docs/evidence/expansion/coverage.txt) | Separate runs and scopes, default five-stage profile only |
| Mutation | [10/10 original](docs/evidence/simulation/release/README.md), [3/3 additional](docs/evidence/expansion/mutations.txt) | Includes broken forwarding, divide by zero and stale code after FENCE.I |
| Gate simulation | [16/16](docs/evidence/expansion/gate.csv) | Zero-delay synthesized FPGA logic with RTL memories |
| Board clock profiles | [25 MHz](docs/evidence/expansion/firmware25.csv) and [40 MHz](docs/evidence/expansion/firmware40.csv) | 15 regular SoC tests per clock and six accelerated simulations per profile |
| Board wrapper | [25 MHz](docs/evidence/expansion/wrapper25.csv) and [40 MHz](docs/evidence/expansion/wrapper40.csv) | Self-test and pin-level monitor checks in RTL |
| Idle interrupt entry | [Three cycles](docs/evidence/expansion/irq.txt) | Pending IRQ to handler EX in the directed test |
| FreeRTOS | [Both cores passed](docs/evidence/expansion/rtos.txt) | Ten tick and task-progress checks per core |
| ASIC logic boundary | [16/16](docs/evidence/expansion/arrays.csv) | RTL firmware tests at modeled 25 MHz with external memory models |

Seeds and repeated runs never increase the distinct test count. The full SoC uses
64 KiB RAM. The processor testbench uses 2 MiB for architecture programs. The suite
does not establish full ISA certification, complete functional coverage or whole-core
formal equivalence. [Counting rules](docs/acceptance-criteria.md) ·
[Baseline verification plan](docs/verification.md) · [Evidence index](docs/evidence/README.md).

**Captured waveform.** A dependent instruction waits for a data response. The PCs
and retirement pulse come from a Verilator VCD with randomized wait states.

![Five-stage memory stall trace](docs/evidence/expansion/load.svg)

[Baseline pipeline animation](docs/media/pipeline.gif) ·
[Simulated serial session](docs/media/serial-session.gif) ·
[Monitor and loader overview](docs/media/overview.mp4)

## Performance

| RV32I performance input, 600 iterations | Two stages | Five stages with caches and prediction |
| --- | ---: | ---: |
| Cycles | 570,616,562 | 507,486,962 |
| CPI | 1.29876 | 1.15507 |
| Instructions per cycle | 0.76997 | 0.86575 |
| I-cache hit / miss or bypass | — | 82.18% / 17.82% |
| D-cache load hit / miss | — | 51.90% / 48.10% |
| Conditional direction accuracy | — | 76.65% |
| Final CRC | bd59 | bd59 |

Both long inputs validated. These are simulation counts with a modeled 50 MHz
timebase. No measured board throughput or certified CoreMark score is claimed.
In the short comparison, the instruction cache suppressed reads without saving
cycles. Data hits saved 57,086 cycles and prediction saved 153,307 more.
[Reproduction, raw counters, IM results and trade-offs](docs/measurements.md).

## FPGA implementation

Yosys and nextpnr, Artix-7 XC7A35T-1CPG236C, monitor image, seed 1.
The clock column is the actual configuration target. The estimate is a timing model.
All entries use 17 block RAM tiles. Both pipeline profiles use four DSP48E1s.

| Configuration | Clock | Estimated maximum | LUTs | FFs | Timing |
| --- | ---: | ---: | ---: | ---: | --- |
| Two stages | 50 MHz | 53.23 MHz | 2,582 | 966 | Pass |
| Five stages | 50 MHz | 32.04 MHz | 3,973 | 1,845 | Fail |
| Five stages | 25 MHz | 31.08 MHz | 3,968 | 1,845 | Pass |
| Five stages, late bypass | 50 MHz | 40.61 MHz | 3,895 | 1,845 | Fail |
| Five stages, late bypass | 40 MHz | 41.04 MHz | 3,874 | 1,845 | Pass |

[Run summaries](docs/evidence/expansion/fpga) · [Baseline placement sweep](docs/evidence/route/README.md) ·
[Earlier timing fixes](docs/phase-reviews/phase-7.md#timing-closure).
The project owner previously used Vivado and the physical Basys 3 on the baseline.
Current images have no attached Vivado reports, board serial logs or physical photographs.
The [board guide](docs/board-guide.md) separates the vendor and board acceptance tests.

## SKY130 physical design

![OpenROAD routed baseline CPU](docs/evidence/sky130/final_all.webp)

The two-stage CPU block occupies 92,153 µm² of standard cells. At a 40 ns period
the extracted typical-corner setup and hold slacks are +23.722 ns and +0.199 ns.
The vectorless power estimate is 3.82 mW. KLayout reopened the GDS, the enabled
default deck reported zero violations and LVS matched. [Checks](docs/evidence/sky130/check.txt)
and [physical design report](docs/physical-design.md) describe the four driver
changes and the boundaries of the analysis. The [SoC logic layout](docs/evidence/sky130/soc/final_all.webp) includes the
peripherals and external memory interfaces. It uses 145,881 µm² of cells with
+24.220 ns setup and +0.172 ns hold slack at the same corner. The RAM and ROM
arrays are outside the layout. [SoC LVS and default deck checks](docs/evidence/sky130/soc/check.txt) passed. No fabrication or foundry sign-off is claimed.

## Build and reproduce

The simulation path targets Apple silicon macOS and Linux. Use Verilator 5.054,
xPack RISC-V GCC 15.2.0, Python 3.9+ and GNU Make. The Linux runs used x86-64.
See [versions](versions.env) and the [toolchain notes](docs/toolchain.md).

```bash
# On a Mac with Xcode command line tools, install missing dependencies only
brew install verilator
scripts/install_riscv_gcc.sh
make check
make pipe
make wave TEST=S-SOC-13
make sim-board PROGRAM=monitor
```

Open the printed pseudo-terminal in a second shell with `screen DEVICE 115200`.
Stop the simulation before starting another build. With the compilers installed,
the following is also the Linux verification sequence.

```bash
scripts/install_official.sh
make official
make pipe-official
make coverage
make pipe-coverage
make inject-bugs
make pipe-mutations
make bench
make bench-long
make bench-bypass
make rtos
make asic-sim
```

For Spike on Linux, install Git, GNU build tools and device-tree-compiler. The
pinned source build requires a C++20 compiler. For the open FPGA flow install
CMake, g++, Boost, Eigen, Python venv and unzip.

```bash
scripts/install_spike.sh
export PATH="$PWD/build/spike/build:$PATH"
make differential
make bypass-verify
scripts/install_open_fpga.sh
export PATH="$HOME/tools/open-fpga/bin:$PATH"
make formal storage-proof
make gate-sim
make route PROGRAM=monitor SEEDS=1
make route-pipe25 SEEDS=1
make firmware25 firmware40 wrapper40
make route-bypass40 SEEDS=1
```

The 50 MHz experiments `make route-pipe SEEDS=1` and `make route-bypass SEEDS=1`
return failure when the clock target is missed. With Vivado 2025.2 on a supported
workstation, run `make bitstream PROGRAM=monitor`. On the connected Mac, install
openFPGALoader, set JP1 to JTAG, put switch 7 down, and run
`make program BITSTREAM=build/route/basys3_top.bit` with the Linux output copied
to that path. Use 115200 baud, 8N1. Switch 7 up and reset enters the loader.
Run `make programs` then `scripts/board.py test`. Follow the
[hardware procedure](docs/board-guide.md) for the supplied archive and pipeline.

For Yosys, OpenROAD and KLayout on Linux, follow [the pinned flow setup](docs/physical-design.md)
then run `make asic-core` and `make asic-soc`. Physical deliverables are packaged
separately from source history.

## Repository guide

| Path | Contents |
| --- | --- |
| [rtl/core](rtl/core), [rtl/pipe](rtl/pipe), [rtl/common](rtl/common) | Baseline, five-stage additions and shared logic |
| [rtl/soc](rtl/soc), [rtl/periph](rtl/periph) | Address decode, APB, memories and devices |
| [fw](fw), [benchmarks](benchmarks) | Startup, applications, RTOS, CoreMark port |
| [tb](tb), [formal](formal), [scripts](scripts) | Testbenches, proofs and automation |
| [fpga](fpga), [asic](asic) | Constraints, synthesis, implementation and physical checks |
| [docs](docs) | [Milestones](docs/roadmap.md), [baseline charts](docs/results.md), [study guide](docs/study-guide.md) and evidence |

Original code uses the [MIT license](LICENSE). See [third-party notices](THIRD_PARTY.md)
for CoreMark, riscv-formal, FreeRTOS, standard cells and tools.
