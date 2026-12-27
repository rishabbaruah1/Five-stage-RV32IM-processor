# Phase 1 review: architecture

Phase 1 produced the architecture, register maps, test plan, acceptance criteria and toolchain. It produced no RTL, firmware or project test results. It was approved on December 26, 2026.

## Decisions

- Original two-stage RV32I core, with Ibex as the fallback.
- Basys 3 as the target, subject to a resource check on the real design in Phase 5.
- Native memory port for RAM and an APB bus for peripherals.
- Verilator and xPack GCC on the Mac; Vivado from Phase 5; the board from Phase 8.

## Challenges and resolutions

- **Common tutorial board retired:** the Arty A7-35T is out of production, so the target became the Basys 3.
- **No native Vivado on macOS:** Vivado moved to Phase 5, on a supported x86-64 lab, borrowed or cloud machine.
- **Compiler too old:** Ubuntu 24.04 ships GCC 13.2, but the official tests need GCC 15. The project pins xPack GCC 15.2.0-1 instead.
- **Warm reset hazard, found on paper:** the reset button does not reload block RAM. The startup code therefore restores `.data` from a clean copy.

## Technical questions

1. **Why two stages instead of five?** At a fixed 50 MHz, a deeper pipeline adds forwarding and load-use stalls without a needed speed gain. Two stages also make precise traps simple. The cost is a longer combinational path, which limits the maximum clock.
2. **Which hazards does this pipeline have?** It has no register data hazards, because each instruction reads and writes registers in the same stage. A taken branch discards one fetched instruction. A load, store or bus wait stalls execute. Separate RAM ports prevent a conflict between fetch and data.
3. **What happens if an interrupt arrives during a UART read?** The read finishes first, and the interrupt is taken before the next instruction. Cancelling and repeating the read would lose a byte, because reading `DATA` removes it from the FIFO.
4. **Why APB instead of AXI4-Lite?** One master issues one request at a time, so AXI's independent channels would go unused. APB has a standard error response and needs less logic per peripheral. The cost is a few extra cycles per register access.
5. **Does passing timing analysis prove the design works at 50 MHz?** No. It shows that constrained paths meet timing under the tool's models. It does not prove correct function, correct constraints or safe clock crossings, so simulation, crossing checks and board tests are all required.

## Remaining limitations

- The core size, cycle counts and critical path are estimates.
- The toolchain has not been run on the Mac, and Vivado has not been run at all.
- The Basys 3 fit is based on stand-in blocks, not this design.
