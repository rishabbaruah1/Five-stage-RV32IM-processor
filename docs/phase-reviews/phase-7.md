# Phase 7 review: FPGA implementation

**State:** files written, Vivado not yet run. AC-6, AC-7 and AC-8 are open.

## Completed

- Basys 3 wrapper with clock generator, reset and pin assignment
- Constraints for all 36 pins, compared by script with Digilent's published file: no differences
- Non-project Vivado script, report checker, netlist simulation script
- Two tests of the wrapper through its pins, using small models of the AMD primitives

## Size estimate

Yosys 0.72 with sv2v 0.0.13, before placement, from `fpga/estimate.sh`. **This is an estimate, not a result
for AC-8.**

| Resource | Estimate | Limit in AC-8 | On the chip |
| --- | --- | --- | --- |
| LUTs | 2,391 (2,327 logic, 64 as memory) | 5,200 | 20,800 |
| Flip-flops | 999 | 6,240 | 41,600 |
| Block RAM tiles | 17 | 20 | 50 |

The register file and the UART FIFOs use LUT memory, as intended. RAM and ROM map to block RAM.

## Decisions

- **One clock.** The MMCM multiplies 100 MHz by 10 and divides by 20. Everything runs at 50 MHz, so the only
  crossings are external inputs.
- **External pins have no timing constraint.** Inputs pass through synchronizers, and nothing outside samples an
  output with our clock. They are declared as false paths, so that real timing problems are not hidden among them.
- **The build fails if timing fails.** The script deletes the bitstream, so it cannot be used by mistake.
- **Fixed names for the memory files.** AMD's synthesis guide states that string parameters cannot be
  overridden from the command line.

## Technical questions

1. **What does setup slack mean here?** The time left in the 20 ns cycle after the slowest path has settled. The
   expected slowest path runs from the instruction RAM through decoder, register file and ALU.
2. **Why is the reset asynchronous at its source but synchronous inside?** It must work before the clock runs, but
   its release must reach all flip-flops in the same cycle. An asynchronous reset near block RAM addresses could
   also corrupt memory.
3. **Why use a script instead of a Vivado project?** The complete input is text under version control, and the same
   command gives the same steps on every machine.
4. **What would you do if timing failed?** Read the critical path report first. The planned step is to register
   the branch decision, which costs one more cycle per taken branch.

## Limitations

- Whether 50 MHz is reached is unknown until Vivado has run.
- The primitive models cover only the settings used here. They do not prove that the MMCM locks on real hardware.
