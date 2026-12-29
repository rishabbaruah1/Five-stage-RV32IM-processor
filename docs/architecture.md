# Architecture

This document describes the original two-stage baseline. See the [five-stage design](pipeline.md)
and [measurement protocol](measurements.md) for the extension.

Status: implemented, tested in simulation, and placed and routed with open-source tools. Cycle counts are
checked by tests. Register details are in [registers.md](registers.md).

## Processor

The core is written for this project instead of integrating an existing one. The choice trades a
higher verification cost for full control of the pipeline and trap logic. Sizes marked "published"
come from each project's own README and were not measured here.

| Option | Size on 7-series | License | Assessment |
| --- | --- | --- | --- |
| Original RV32I core (chosen) | 1,200 to 1,800 LUTs (estimate) | MIT | Highest verification effort |
| [Ibex](https://github.com/lowRISC/ibex) | Not checked | Apache-2.0 | Heavily verified; kept as the fallback |
| [Hazard3](https://github.com/Wren6991/Hazard3) | Not checked | Apache-2.0 | 3 stages with debug support |
| [PicoRV32](https://github.com/YosysHQ/picorv32) | 761 to 2,019 LUTs (published) | ISC | Interrupts use a custom scheme, not the RISC-V standard |
| [VexRiscv](https://github.com/SpinalHDL/VexRiscv) | From about 504 LUTs (published) | MIT | Written in SpinalHDL, not SystemVerilog |

If the core cannot pass its Phase 4 exit tests, Ibex replaces it behind a small port adapter and
the documentation changes to say the processor is third-party.

### Instruction set

- **Included:** RV32I base, Zicsr for control registers, and Zifencei so the boot loader can run freshly written code.
- **No multiply or divide (M):** firmware uses GCC's software routines. It is the first extension to add later.
- **No compressed instructions (C):** they complicate fetch alignment, and 64 KiB holds this firmware without them.
- **No atomics, user mode or memory protection:** there is one hart and only trusted code.

### Microarchitecture

```text
  Stage 1: fetch            Stage 2: execute
 +-----------------+       +------------------------------------------------+
 | next-PC select  |       | decoder --> registers --+--> ALU, compare      |
 |       |         |       |                 ^       |                      |
 |       v         |       |                 |       +--> address adder     |
 | RAM or boot ROM |------>|                 |                    |         |
 +-----------------+       | traps, CSRs     +--------------- load/store    |--> data port
         ^                 +------------------------------------------------+
         |                      |                          |
         +---- trap vector -----+- branch or jump target --+
```

Each instruction reads registers, computes and writes back in the same stage. The next instruction therefore always sees current values, and a trap never has to cancel an older instruction.

| Instruction type | Cycles | Reason |
| --- | --- | --- |
| ALU, CSR, untaken branch | 1 | Completes in execute |
| Load or store to RAM | 2 | Address cycle, then data or completion cycle |
| Taken branch, jump, trap, `MRET` | 2 | The fetched instruction is discarded |
| Peripheral access | 4 | Bus registers on both sides isolate timing |

The planning estimate was 1.4 cycles per instruction, assuming 30% memory operations and 12% taken control
transfers. Real firmware is slower: seven complete programs need [1.59 to 1.83](results.md#speed) cycles per
instruction in simulation. `S-SOC-12` measures the cycles in the table with `mcycle`.

**Critical path:** instruction memory output, decode, register read, and then either the ALU and the register
file, or the address adder and the data memory. After place and route with open-source tools this takes 18 to
19.5 ns of the 20 ns cycle. Four properties keep it that short:

- Branches, jumps, loads and stores compute their address in one adder outside the ALU.
- A taken branch goes into the fetch address register instead of straight to the memory. This costs one cycle.
- A memory read starts before its address has been decoded. A write uses the registered decoder output one
  cycle later, when the access completes anyway.
- Only the fields that change state wait until an instruction is known to be legal.

**Trade-off:** a classic five-stage pipeline would clock faster but needs forwarding, load-use stalls and harder trap logic. At a fixed 50 MHz that extra speed goes unused.

## SoC

See the block diagram in the [README](../README.md).

Fetches and data accesses use different RAM ports, so they never compete.

### Bus

The core issues one data request at a time and waits for a done-or-error reply. RAM and ROM answer directly. Everything else sits behind an APB bridge.

| Bus option | Assessment |
| --- | --- |
| APB (chosen for peripherals) | Arm standard, two-phase transfer, error response, very small slaves |
| AXI4-Lite | Widely used, but five channels per slave add logic and test cases that a single one-at-a-time master cannot exploit |
| Wishbone | Simple and open, but less common in commercial IP |
| AHB-Lite | Pipelined transfers would only help the RAM path, which is already direct |

### Memory map

| Start | End | Size | Region | Allowed access |
| --- | --- | --- | --- | --- |
| `0x0000_0000` | `0x0000_0FFF` | 4 KiB | Unmapped on purpose | None, so null pointers fault |
| `0x0000_1000` | `0x0000_1FFF` | 4 KiB | Boot ROM | Fetch, read |
| `0x0200_0000` | `0x0200_FFFF` | 64 KiB | Timer and software interrupt | 32-bit read, write |
| `0x1000_0000` | `0x1000_0FFF` | 4 KiB | UART | 32-bit read, write |
| `0x1000_1000` | `0x1000_1FFF` | 4 KiB | GPIO | 32-bit read, write |
| `0x1000_2000` | `0x1000_2FFF` | 4 KiB | Interrupt controller | 32-bit read, write |
| `0x1000_3000` | `0x1000_3FFF` | 4 KiB | System info | 32-bit read, write |
| `0x8000_0000` | `0x8000_FFFF` | 64 KiB | RAM | Fetch, any-size read, write |

Every other address raises an access fault. So do ROM writes, byte or halfword accesses to peripherals, undefined register offsets, and fetches outside ROM and RAM.

RAM needs 16 RAMB36 blocks and the ROM needs 1, so 17 of the 50 block RAM tiles (34%).

### Clock and reset

- **Clock:** the 100 MHz board oscillator feeds one MMCM, which produces 50 MHz. All logic uses that single clock.
- **Reset sources:** the center button and loss of MMCM lock.
- **Reset style:** synchronous and active high inside the design. The request asserts immediately and releases through a two-flop synchronizer.
- **Why synchronous:** an asynchronous reset on registers that drive block RAM addresses can corrupt RAM contents on 7-series parts.
- **Crossings:** UART receive, switches, buttons, Pmod inputs and reset are asynchronous. Each gets a two-flop synchronizer marked `ASYNC_REG`.

## Exceptions and interrupts

Every trap is precise: `mepc` names the exact instruction, and nothing after it has taken effect.

| `mcause` | Trap | `mtval` |
| --- | --- | --- |
| 0 | Jump or taken branch to a misaligned address | Target address |
| 1 | Fetch outside ROM and RAM | Fetch address |
| 2 | Illegal instruction or CSR access | Instruction bits |
| 3 | `EBREAK` | 0 |
| 4, 6 | Misaligned load, store | Data address |
| 5, 7 | Load, store access fault | Data address |
| 11 | `ECALL` | 0 |
| Interrupt 11 | External: UART or GPIO | 0 |
| Interrupt 3 | Software | 0 |
| Interrupt 7 | Timer | 0 |

- **Priority:** external, then software, then timer. This is the order in the privileged spec.
- **When taken:** between instructions. A bus access that has started always finishes first, so a UART read is never lost or repeated.
- **Entry:** hardware saves the PC and cause, disables interrupts, and jumps to the single address in `mtvec`. `MRET` restores the previous interrupt enable.
- **Nesting:** off in version 1. Handlers stay short and queue work for the main loop.
- **`WFI`:** pauses until an enabled interrupt is pending.

**Control registers with real state:** `mstatus`, `mie`, `mip`, `mtvec`, `mepc`, `mcause`, `mtval`, `mscratch`, `mcycle`, `minstret` and their high halves. The remaining mandatory machine registers read as fixed values. Any other CSR address is an illegal instruction.

## Firmware

The firmware is C and a small amount of assembly, with no operating system, heap or standard C library.

### Boot sequence

1. Reset starts the core at `0x0000_1000` in the boot ROM.
2. The ROM reads switch 7. Off jumps to the program already in RAM at `0x8000_2000`; on starts the UART loader.
3. The loader receives a program and its CRC-32 over the UART. It runs `FENCE.I` and jumps only if the CRC
   matches.
4. The startup code sets the stack, trap vector and trap stack, copies `.data`, clears `.bss`, and calls `main`.
5. When a program ends and switch 7 is on, it returns to the loader, so a script can run many programs in a
   row without a reset.

The loader matters for more than convenience. It lets a script load and run every hardware test without rebuilding the bitstream.

### Loader protocol

115,200 baud, 8N1. The loader prints `rv32-soc loader` and then accepts frames. All words are little-endian.

| Field | Size | Contents |
| --- | --- | --- |
| Marker | 4 bytes | `RV32`. Everything before it is ignored |
| Length | 4 bytes | Program size: a multiple of 4, at most 56 KiB |
| Entry | 4 bytes | Start address, inside the program |
| Program | Length | Written to `0x8000_2000` onward |
| CRC-32 | 4 bytes | Over length, entry and program (the CRC used by Ethernet and zlib) |

The loader answers with one letter and waits for another frame after an error:

| Answer | Meaning |
| --- | --- |
| `K` | Program accepted and started |
| `L` | Length or entry address not usable |
| `C` | CRC does not match |
| `T` | The sender stopped for more than half a second inside a frame |

### RAM layout

| Address | Contents | Reason |
| --- | --- | --- |
| `0x8000_0000` to `0x8000_1FFF` | Main stack, 8 KiB, growing down | An overflow runs into unmapped space and faults, instead of silently corrupting data |
| `0x8000_2000` onward | Code, constants, and a clean copy of `.data` | Fixed entry point for ROM and loader |
| After that | Live `.data`, then `.bss` | Rebuilt at every start |
| After `.bss` | Trap stack, 512 bytes | Handlers still work after a main-stack overflow |

The clean `.data` copy prevents a common FPGA bug. The reset button does not reload block RAM, so without the copy a restarted program would see modified variables.

### Code structure

- **Trap entry (assembly):** swaps to the trap stack through `mscratch`, saves the 16 caller-saved registers, calls one C dispatcher, restores, and executes `MRET`.
- **Drivers:** UART (`uart.c` polled, `uart_buffered.c` interrupt-driven with ring buffers), timer, and interrupt registration (`trap.c`). GPIO needs no driver, because its set and clear registers are used directly.
- **Applications:** `hello`, `blink` (timer interrupt), `buttons` (debouncing), `monitor` (memory and register
  access over UART), `echo` (soak test) and `selftest`.
- **Tests:** each program in `fw/tests` checks one part of the system and reports over the UART and the `TEST`
  register. The same binary runs in simulation and on the board.
