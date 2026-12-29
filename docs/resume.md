# Résumé bullets

Use the bullets that reflect your own contributions and be prepared to explain
the design decisions and reproduce the corresponding evidence.

- Implemented a [five-stage RV32IM processor](pipeline.md) in SystemVerilog with forwarding, iterative division, direct-mapped caches and two-bit branch prediction. Reduced simulated cycles by [11.06%](measurements.md) on the same RV32I CoreMark image.
- Verified the [two-stage SoC](evidence/expansion/baseline.csv) with 222 original self-checking tests and the [five-stage core](evidence/expansion/pipeline-official.csv) with 54 applicable RISC-V architectural programs. Compared [106,770 retirements](../README.md#verification) against Spike across multiple configurations.
- Routed [Basys 3 FPGA designs](evidence/expansion/fpga) at 50 MHz for RV32I and 40 MHz for RV32IM using Yosys and nextpnr. Traded an extra dependency stall for improved timing on the five-stage core.
- Took an RV32I [CPU block](physical-design.md) through SKY130 placement, clock-tree synthesis, routing, extraction and GDSII generation. Achieved positive typical-corner setup and hold margins and matching KLayout LVS.
