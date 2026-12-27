# Phase 3 review: core datapath

**State:** complete in simulation on Linux.

## Completed

- Register file, ALU, decoder, load/store unit, and the two-stage core that connects them
- 74 tests: 12 ALU, 4 register file, 10 decoder, 10 load/store and 38 instruction programs
- Waveforms of a [load stall](../evidence/simulation/phase-3/load-stall.svg) and a
  [jump flush](../evidence/simulation/phase-3/jump-flush.svg)

The roadmap placed the 39 official I tests here. Their startup code writes control registers, so they were
run at the end of Phase 4 instead.

## Decisions

- **The branch target is registered.** The approved plan drove it straight to the RAM address in the same
  cycle but also listed taken branches as two cycles. Both cannot be true. Registering it matches the two
  cycles and shortens the path to the RAM address pins.
- **Illegal means "not recognized".** The decoder starts from nothing and accepts known encodings, so a
  new or reserved encoding cannot act like a legal one.
- **Loads wait in the execute stage.** The next instruction starts only after the data is written, so there
  is no load-use hazard to detect.

## Challenges

- **A testbench bug in the register file test.** Writes that followed a run of read checks started too late
  and missed their clock edge. A correct register file failed, which exposed it.
- **ADDI looked like SUB.** Bit 30 selects SUB for register instructions but is an ordinary immediate bit
  in ADDI. The decoder passes it on only for register operations and SRAI, and `U-DEC-06` checks an ADDI
  with that bit set.

## Technical questions

1. **What happens on a load?** The address goes out in the first cycle. The core holds the fetch address
   and the current instruction until the bus answers, then writes the loaded value. RAM answers in the
   second cycle.
2. **Why does a taken branch cost two cycles?** The next sequential instruction is already being fetched
   when the branch is decided. It is discarded, and the target arrives one cycle later.
3. **How can the ALU compare registers and the core compute a branch target in one cycle?** They use
   separate adders. The ALU compares, and a small adder computes PC + immediate.
4. **Why does JALR clear bit 0?** The ISA requires it, so software can keep a flag in that bit of a function
   pointer.

## Limitations

- No branch prediction, so every taken branch and jump costs an extra cycle.
- Timing and size of the complete core are not known yet.
