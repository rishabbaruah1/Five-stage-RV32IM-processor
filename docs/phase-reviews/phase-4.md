# Phase 4 review: traps

**State:** complete in simulation on Linux. AC-1 and AC-2 are met.

## Completed

- Machine-mode control registers, nine exceptions, three interrupts, `MRET`, `WFI` and `FENCE.I`
- 14 CSR unit tests and 24 trap programs
- 46 of 46 official RISC-V tests, plus the official `ExceptionsSm-00` machine-mode test
- Waveforms of [interrupt entry](../evidence/simulation/phase-4/interrupt-entry.svg) and
  [MRET](../evidence/simulation/phase-4/mret.svg)
- Longest measured interrupt latency: 3 cycles (limit: 8)

## Decisions

- **Interrupts replace the instruction in execute.** The interrupted instruction has no effect, and `mepc`
  points to it, so it runs after `MRET`.
- **A started bus access always finishes.** A peripheral read may have side effects, so it cannot be
  cancelled and repeated. This is the only thing that delays an interrupt besides a bubble in the pipeline.
- **`WFI` completes before the interrupt is taken.** `MRET` then returns to the next instruction instead of
  waiting again.
- **The official tests run without their Ruby tool.** It validates a configuration file and could not be
  installed in the development environment. A short script follows the same build steps, and the settings
  it would generate are written by hand in `tb/official/config/`.

## Challenges

- **A wrong expectation in a test.** The fetch-fault program checked that the link register was greater than
  the address it should have equalled. The core was right and the test was corrected.
- **The reference model rejected its memory map.** Sail needs regions in ascending order.
- **Was 46 of 46 believable?** Two bugs were injected to check: an SRA that shifts in zeros and a JALR that
  keeps bit 0. The official tests caught both.

## Technical questions

1. **What makes a trap precise?** `mepc` identifies one instruction, all earlier ones are complete, and that
   one and later ones have changed nothing. With one instruction in execute at a time, it is enough to
   block that instruction's writes.
2. **An interrupt arrives during a load from a UART. What happens?** The load completes, its data is written,
   and the next instruction is replaced by the trap. `I-TRAP-19` checks this with a register that counts
   reads.
3. **Why is `mepc` for ECALL the ECALL itself?** The handler may need to inspect or repeat it. To continue,
   software adds 4.
4. **Why can `WFI` wake up while interrupts are globally disabled?** The specification allows it so that a
   program can sleep, then handle the event in line without a trap.
5. **How was the interrupt test made thorough?** `I-TRAP-20` injects an interrupt after 1 to 119 cycles into
   a loop with branches, loads and stores, and checks the result each time.

## Limitations

- Interrupts do not nest. A long handler delays all others.
- There is no memory protection, so a program can overwrite its own trap handler.
