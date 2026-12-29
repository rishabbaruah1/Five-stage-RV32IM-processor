# Peripheral registers

The RTL in `rtl/periph/` and the firmware header `fw/lib/soc.h` implement this file.

All registers are 32 bits wide. Reserved bits read as zero and ignore writes. "Write 1 to clear" bits stay set if a new event arrives in the same cycle, so no event is lost.

Writes to read-only registers are ignored. An offset that is not listed returns a bus error, which the core
reports as an access fault. Registers accept only word accesses.

## UART, base `0x1000_0000`

Format is 8 data bits, no parity, 1 stop bit. Transmit and receive each have a 16-byte FIFO.

| Offset | Name | Access | Reset | Fields |
| --- | --- | --- | --- | --- |
| `0x00` | `DATA` | Read, write | `0x8000_0000` | Read takes one received byte from bits 7:0; bit 31 = 1 means the FIFO was empty. Write queues bits 7:0 for transmit |
| `0x04` | `STATUS` | Mixed | `0x0000_000A` | 0 receive data ready, 1 transmit FIFO empty, 2 transmit FIFO full, 3 transmitter idle, 4 receive overrun, 5 framing error, 6 transmit overflow. Bits 4 to 6 are write 1 to clear |
| `0x08` | `CTRL` | Read, write | `0` | 0 transmit enable, 1 receive enable, 2 receive interrupt enable, 3 transmit-empty interrupt enable, 4 internal loopback |
| `0x0C` | `BAUDDIV` | Read, write | `434` | Bits 15:0 = clocks per bit. Values below 16 are stored as 16. Change only while idle |

A byte that arrives without a valid stop bit is dropped and sets the framing error flag. The receiver then
waits for the line to return high, so a long break counts as one error. During loopback the transmit pin
stays high.

50 MHz ÷ 434 = 115,207 baud, which is 0.006% fast. The receiver samples mid-bit, and tests check that a sender may be 2% off in either direction.

## GPIO, base `0x1000_1000`

| Offset | Name | Access | Reset | Fields |
| --- | --- | --- | --- | --- |
| `0x00` | `IN` | Read | Pin state | Synchronized pin values |
| `0x04` | `OUT` | Read, write | `0` | Output values |
| `0x08` | `OE` | Read, write | `0` | 1 = drive the pin |
| `0x0C` | `SET` | Write | n/a | Writing 1 sets that `OUT` bit |
| `0x10` | `CLR` | Write | n/a | Writing 1 clears that `OUT` bit |
| `0x14` | `RISE_IE` | Read, write | `0` | Rising-edge interrupt enable |
| `0x18` | `FALL_IE` | Read, write | `0` | Falling-edge interrupt enable |
| `0x1C` | `IRQ_STAT` | Write 1 to clear | `0` | Edge seen on an enabled pin |

Separate set and clear registers let an interrupt handler and main code change different pins without a read-modify-write race.

| Bits | Basys 3 connection |
| --- | --- |
| 7:0 | LEDs 7 to 0 |
| 15:8 | Switches 7 to 0; bit 15 selects the boot loader |
| 19:16 | Up, left, right and down buttons, debounced in firmware |
| 27:20 | Pmod JA, bidirectional |
| 31:28 | LEDs 11 to 8 |

## Timer, base `0x0200_0000`

The layout matches the common RISC-V CLINT, so existing timer code ports easily.

| Offset | Name | Access | Reset | Fields |
| --- | --- | --- | --- | --- |
| `0x0000` | `MSIP` | Read, write | `0` | Bit 0 raises the software interrupt |
| `0x4000`, `0x4004` | `MTIMECMP` low, high | Read, write | All ones | Interrupt while `MTIME` ≥ `MTIMECMP` |
| `0xBFF8`, `0xBFFC` | `MTIME` low, high | Read, write | `0` | Counts every 20 ns clock |

A 32-bit core needs two accesses for each 64-bit value. Drivers read high, low, high until the high words match. They write all ones to compare-low first, so no false interrupt fires mid-update.

## Interrupt controller, base `0x1000_2000`

| Offset | Name | Access | Reset | Fields |
| --- | --- | --- | --- | --- |
| `0x00` | `PENDING` | Read | `0` | 0 UART, 1 GPIO. Follows the peripheral's request level |
| `0x04` | `ENABLE` | Read, write | `0` | Same bits; 1 = pass to the core |

The handler clears the cause in the peripheral itself. A full RISC-V PLIC adds priorities and claim registers that two sources do not need.

## System info, base `0x1000_3000`

| Offset | Name | Access | Reset | Fields |
| --- | --- | --- | --- | --- |
| `0x00` | `ID` | Read | `0x5256_3332` | ASCII "RV32" |
| `0x04` | `CLK_HZ` | Read | `50000000` | Lets drivers compute baud and delays |
| `0x08` | `SCRATCH` | Read, write | `0` | Bus test register |
| `0x0C` | `TEST` | Read, write | `0` | 0 running, 1 pass, otherwise (test number × 2) + 1 for a failure |

The simulator watches `TEST` to end a run. The same binary on the board also reports its result over UART.
