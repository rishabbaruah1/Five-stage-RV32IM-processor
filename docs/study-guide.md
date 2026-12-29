# Study guide

This document describes the original two-stage baseline. See the [five-stage design](pipeline.md)
and [measurement protocol](measurements.md) for the extension.

A reading order for understanding the design, with the file to open at each step and something to try.

## Reading order

| Step | Read | Understand |
| --- | --- | --- |
| 1 | [Architecture](architecture.md), `rtl/common/rv32_pkg.sv` | The two stages, the memory map, the names used everywhere |
| 2 | `rtl/core/regfile.sv`, `alu.sv`, `decoder.sv` | How an instruction word becomes control signals and a result |
| 3 | `rtl/core/lsu.sv`, `rv32_core.sv` | Stalls, flushes, exception priority, when an instruction counts as retired |
| 4 | `rtl/core/csr.sv`, `fw/lib/trap_entry.S`, `trap.c` | A trap from the interrupt wire to the C handler and back |
| 5 | `rtl/soc/soc_bus.sv`, `apb_bridge.sv` | Address decoding, error replies, the APB protocol |
| 6 | `rtl/periph/uart_rx.sv`, `uart.sv`, `timer.sv` | Oversampling, FIFOs, sticky flags, 64-bit values on a 32-bit bus |
| 7 | `fw/boot/`, `fw/lib/start.S`, `soc.ld` | From reset to `main` |
| 8 | `fw/lib/uart_buffered.c`, `fw/apps/echo.c` | Interrupt-driven I/O without locks |
| 9 | `tb/lib/`, `tb/unit/uart_tb.sv`, `tb/soc/soc_tb.sv` | How the tests drive and check all of this |

## Follow one signal

1. **A load:** `make wave TEST=I-ISA-13`. Watch `dmem_req`, `dmem_ready`, `stall` and `ex_pc`.
2. **An interrupt:** `make wave TEST=S-SOC-07`. Watch `irq_timer`, `take_irq`, `trap`, `mepc` and `mret`.
3. **A received byte:** `make wave TEST=U-UART-10`. Watch `rxd_i`, `state`, `sample` and `valid_o`.

Open the `.vcd` file that the command names in Surfer.

## Experiments

Break something and predict which tests fail before running `make test`. Then compare.
`tb/injected_bugs.json` has 10 examples; undo changes with `git checkout rtl`.

- Remove `!lsu_busy` from `take_irq` in `rv32_core.sv`. Which peripheral access goes wrong?
- Change `>=` to `==` in `timer.sv`. When would software miss a deadline?
- Swap the two writes to `mtimecmp` in `fw/lib/timer.c`. Why does the order matter?
- Remove the `.data` copy from `start.S`. Which test notices, and when would a user?

## Questions to be able to answer

Each phase review ends with questions and answers: [core](phase-reviews/phase-3.md),
[traps](phase-reviews/phase-4.md), [bus and peripherals](phase-reviews/phase-5.md),
[system and firmware](phase-reviews/phase-6.md), [FPGA](phase-reviews/phase-7.md).

**Overview questions**

1. **Describe the project in one minute.** A 32-bit RISC-V system-on-chip in SystemVerilog: a two-stage
   processor with precise traps, a small bus, four peripherals, a boot loader and bare-metal C firmware for
   an Artix-7 board. It is checked by 222 original tests, the official RISC-V tests, injected bugs and line
   coverage, and it meets 50 MHz after an open-source place and route.
2. **Why two stages?** The target is 50 MHz. Two stages avoid forwarding and make traps simple, because only
   one instruction can change state at a time. More stages would raise the clock but not the speed at a
   fixed 50 MHz.
3. **What limits performance?** Every load, store and taken branch costs a second cycle, and there is no
   hardware multiplier. A branch target buffer or an M extension would be the first improvements.
4. **What is the weakest part?** The checked-in timing result comes from open-source tools with about 0.5 ns to spare
   in the worst placement. Vivado and board runs were completed, but their detailed results are not in this repository.
   The design also has no memory protection or interrupt nesting.
