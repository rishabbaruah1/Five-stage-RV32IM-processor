# Phase 7 review: FPGA implementation

**State:** placed and routed at 50 MHz with open-source tools; a Vivado build was also run. The Vivado report
data is not included here, so AC-6, AC-7 and AC-8 cannot be confirmed from this repository.

## Completed

- Basys 3 wrapper with clock generator, reset and pin assignment
- Constraints for all 36 pins, compared by script with Digilent's published file: no differences
- Non-project Vivado script, report checker, netlist simulation script
- Two tests of the wrapper through its pins, using small models of the AMD primitives
- Place and route with Yosys and nextpnr (`make route`), and the timing fixes that it led to
- System tests on the synthesized netlist (`make gate-sim`)

## Timing closure

The first place and route missed 50 MHz with every seed. Simulation cannot show this, because it has no delays.

The slowest path ran from the instruction memory through the decoder, the register file, the ALU and the address
decoder to the enable pin of the data memory: 25 ns in a 20 ns cycle. Trying more seeds gained 2 MHz, so the
problem was the structure. Each change below removes one unnecessary dependency:

Highest clock in MHz over five placement seeds:

| Change | Commit | Lowest | Median | Highest |
| --- | --- | --- | --- | --- |
| Start | `7414300` | 39.6 | 41.1 | 41.9 |
| Selects do not wait for the legality check | `0592293` | 38.2 | 40.2 | 42.5 |
| One address adder outside the ALU | `9714eba` | 41.7 | 45.5 | 47.3 |
| Memories do not wait for the address decoder | `95962f0` | 43.9 | 46.9 | 49.5 |
| APB data does not wait for the decoder | `d400dab` | 44.2 | 46.7 | 48.1 |
| Counters and control registers | `e184fff` | 51.2 | 54.9 | 55.2 |

The first and the fourth change did not help by themselves; the differences are within the variation between seeds.
Another path of about the same length was still there. The gain appears once the next change removes that path too.

![Clock frequency after each change](../media/timing-steps.svg)

No change adds a clock cycle. The seven benchmark programs execute the same number of instructions in the same
number of cycles as before, and all tests pass.

The planned fallback, registering the branch decision, was not needed. It would have cost one cycle for each
taken branch.

The [route evidence](../evidence/route/README.md) has all numbers, the tool versions and the limits of this result.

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
   slowest paths start at the instruction memory. They pass the decoder, the register file and the ALU and end at a
   register, or pass the address adder and end at the data memory.
2. **Why is the reset asynchronous at its source but synchronous inside?** It must work before the clock runs, but
   its release must reach all flip-flops in the same cycle. An asynchronous reset near block RAM addresses could
   also corrupt memory.
3. **Why use a script instead of a Vivado project?** The complete input is text under version control, and the same
   command gives the same steps on every machine.
4. **What did you do when timing failed?** Read the critical path report first, and ask of each step on the path
   whether the result really needs it. A memory read does not need the decoded address, and an operand
   select does not need to know whether the instruction is legal.
5. **Is it safe to read a memory before its address has been checked?** Yes, a read of block RAM changes nothing, and
   the result is ignored if the address was wrong. A write is different, so it waits for the registered decoder
   output. `U-BUS-07` checks that writes to 500 unmapped addresses leave the RAM unchanged.

## Limitations

- nextpnr's timing model is calibrated against Vivado, but only Vivado's own report decides AC-6. The margin in the
  slowest placement is 0.5 ns.
- The primitive models cover only the settings used here. They do not prove that the MMCM locks on real hardware.
- The Vivado build was run, but its reports are not included in the committed evidence.
