# Phase 6 review: system and firmware

**State:** complete in simulation. AC-3, AC-4, AC-5 and AC-13 are met.

## Completed

- Complete SoC, boot loader, startup code, trap handling, UART and timer drivers
- Six applications and 13 firmware test programs
- 22 system tests with compiled firmware on the complete SoC
- Automated injection of 10 RTL bugs
- A simulated board with a serial port (`make sim-board`)
- [Evidence](../evidence/simulation/phase-6/README.md) and a waveform of a
  [timer interrupt ending WFI](../evidence/simulation/phase-6/timer-wakeup.svg)

## Decisions

- **The same test programs run in simulation and on the board.** They report over the UART and a register, so
  only the loading method differs.
- **Handlers have their own stack.** After a stack overflow the main stack pointer is unusable, but the
  handler still works. `S-SOC-04` provokes this.
- **`.data` is copied at every start.** A reset does not reload block RAM. Without the copy, a restarted program
  would see changed variables.
- **Ring buffers need no lock**, because each index has one writer. Only the shared UART control register is
  changed with interrupts off.
- **A program returns to the loader when switch 7 is on.** This allows ten test runs in a row without touching
  the board.

## Challenges

- **The instruction tests missed an injected bug.** JALR kept bit 0 of its target. Memory ignores that bit, so the
  jump test passed. It now reads the program counter back. The official tests had caught the same bug.
- **Short delays are inaccurate.** Converting microseconds to cycles takes about 800 cycles without a hardware
  divider, so delays below 16 µs are not possible. This is documented in `timer.h`, and the tests check delays from 100 µs.
- **A passing test was reported as failed.** The program's last output had no line end, so the verdict was not
  at the start of a line. The testbench now starts a new line first.
- **`make check` hung in a clean clone.** A self-test ran every program before any had been built, and each one
  waited for its timeout. The self-test now uses only the small example tests, and a missing program stops the
  simulation with a clear message.
- **The slow simulated board failed three tests.** At 1.8 MHz the firmware cannot echo a continuous stream or
  keep 100 µs deadlines. At the real 50 MHz clock all 18 board tests pass in simulation.

## Technical questions

1. **What happens between reset and `main`?** The core starts in the boot ROM, which reads switch 7 and jumps to
   RAM. `start.S` turns interrupts off, sets both stacks and the trap vector, copies `.data`, clears `.bss` and
   calls `main`.
2. **Why does the loader run `FENCE.I`?** The core may already have fetched an old instruction from the
   memory that was just written. `FENCE.I` discards it.
3. **How does a trap handler get a stack?** `mscratch` holds the trap stack pointer. The first instruction swaps it
   with `sp`, and the last one before `MRET` swaps back.
4. **Why does the interrupt handler save only 16 registers?** The C calling convention makes the called function
   preserve the others. `S-SOC-05` interrupts a computation that uses all of them at 200 points.
5. **How do you know that the tests are good?** Coverage shows only that code ran. Injecting bugs shows whether a
   wrong result is noticed, and it exposed one weak test here.

## Limitations

- An exception inside an interrupt handler is reported but cannot be continued.
- The loader has no password or signature. Anyone with access to the serial port can load a program.
