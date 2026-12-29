# Phase 5 review: bus and peripherals

**State:** complete in simulation. The planned trial build was done later, with
[open-source tools](phase-7.md#timing-closure) instead of Vivado, and found a timing problem.

## Completed

- RAM, boot ROM, address decoder and APB bridge
- UART, GPIO, timer, interrupt controller, system information, reset and input synchronizers
- 86 unit tests: 16 bus, 8 memory, 24 UART, 14 GPIO, 10 timer, 8 interrupt controller, 6 reset
- Waveform of a [UART frame](../evidence/simulation/phase-5/uart-frame.svg)

## Decisions

- **The slaves need no wait states.** The bridge supports `PREADY`, and the tests use it, but every peripheral
  here answers at once. Leaving the port out keeps the slaves small.
- **A new event wins over a clear.** If software clears a flag in the same cycle as a new event, the flag
  stays set. One extra interrupt is harmless; a lost one is not.
- **A framing error drops the byte**, and the receiver waits for the line to go high. A break therefore counts
  as one error instead of a stream of zeros.
- **Interrupt requests are levels.** They end when the cause is removed, so no acknowledge register is needed.

## Challenges

- **Four tests were too weak.** Seeded faults showed that nothing noticed a second bus access in the reply cycle, a
  GPIO edge lost during a clear, unsynchronized pin values, or a write to the upper timer half that cleared the
  lower half. Each test was extended until it failed with the fault present.
- **One seeded fault cannot be caught.** Combining the raw reset with its synchronized version changes nothing
  that simulation can see, because the synchronizer already asserts immediately.

## Technical questions

1. **How does the UART receiver find the middle of a bit?** It waits for the falling edge of the start bit,
   counts half a bit time, checks that the line is still low, and then samples once per bit time.
2. **How much clock error can it tolerate?** The last sample is 9.5 bit times after the start edge and must stay
   within half a bit, so about 5% in theory. `U-UART-17` and `U-UART-18` check 2% in both directions.
3. **How does the FIFO tell full from empty?** Its pointers have one more bit than the address. Equal pointers
   mean empty; equal addresses with different top bits mean full.
4. **Why write all ones to the lower half of `mtimecmp` first?** The two halves are written separately. Without that
   step, the combined value could briefly be in the past and raise a false interrupt.
5. **Why two flip-flops on every input?** The first can become metastable if the input changes at the clock
   edge. The second gives it a full cycle to settle. Simulation cannot show this effect, so the structure and
   Vivado's crossing report have to prove it.

## Limitations

- The baud divider must not change while a byte is moving.
- There is no hardware flow control. Software must empty the 16-byte FIFO within 1.4 ms at 115,200 baud.
