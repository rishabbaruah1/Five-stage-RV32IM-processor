# Modules

| Module | Purpose | Points to notice | Tests |
| --- | --- | --- | --- |
| [regfile](regfile.md) | 31 registers and x0 | No reset, so it fits in LUT RAM | `U-RF` |
| [alu](alu.md) | Arithmetic and comparisons | One subtractor serves SUB and the signed and unsigned comparisons | `U-ALU` |
| decoder | Instruction word to control signals | Starts from "illegal" and accepts known encodings | `U-DEC` |
| lsu | Loads and stores | Byte lanes, sign extension, misalignment; keeps a request until its reply | `U-LSU` |
| csr | Control registers, trap state | Interrupt priority; a trap wins over a register write | `U-CSR` |
| rv32_core | The pipeline | One registered redirect address for branches, jumps, traps and `MRET` | `I-ISA`, `I-TRAP` |
| ram, rom | Block RAM | Read-first data port with byte enables | `U-MEM` |
| soc_bus | Address decoder | Decodes every address bit; a hole replies with an error | `U-BUS` |
| apb_bridge | APB master | Registers on both sides; rejects partial words | `U-BUS` |
| uart, uart_tx, uart_rx | Serial port | 16-byte FIFOs, middle-of-bit sampling, false start filter, break handling | `U-UART` |
| fifo | Byte queue for the UART | One extra pointer bit tells full from empty | `U-UART` |
| gpio | 32 pins | Set and clear registers, edge interrupts, no lost edges | `U-GPIO` |
| timer | 64-bit timer, software interrupt | CLINT register layout; registered comparison | `U-TMR` |
| intc | Interrupt controller | Level-sensitive; no acknowledge needed | `U-INTC` |
| sysinfo | ID, clock rate, test result | Firmware computes baud rate and delays from `CLK_HZ` | `U-INTC` |
| synchronizer, reset_sync | Clock crossings | Two flip-flops, `ASYNC_REG` | `U-RST` |
| soc_top | Connects everything | No FPGA-specific parts | `S-SOC` |
| basys3_top | Board wrapper | MMCM, pads, pin assignment | `S-BRD` |

Every peripheral has the same APB port, answers in the first access cycle and ignores writes to read-only
registers.

Run one suite with `make test TEST=U-ALU`. To see its signals, run `make wave TEST=U-ALU-08` and open the
`.vcd` file it names in Surfer (`brew install surfer`).

## How the unit tests were checked

- The register file and ALU testbenches ran against 24 deliberately wrong designs before the real modules
  existed. The tests caught 23, and lint caught the ALU with a latch.
- For the bus and peripherals, single faults were seeded into the finished modules. Tests that missed one were
  strengthened; the [phase reviews](../phase-reviews/phase-5.md) name them.
- `make inject-bugs` repeats 10 such faults automatically (AC-4).
