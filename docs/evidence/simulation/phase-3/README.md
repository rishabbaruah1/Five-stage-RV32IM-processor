# Phase 3 evidence: register file, ALU and datapath

- **Commit:** `dd1b3dc`, from a clean clone
- **Machine:** Ubuntu 24.04, x86-64. Not yet run on the Mac.
- **Date:** December 27, 2026

| Result | Command | Label |
| --- | --- | --- |
| `U-RF`: 4 of 4 tests, 226 comparisons | `make test` | Simulated |
| `U-ALU`: 12 of 12 tests, 6,296 comparisons | `make test` | Simulated |
| Line coverage of `rtl/`: 15 of 16 lines (93.8%) | `make coverage` | Simulated |
| Register file: 112 LUTs, 0 flip-flops | Yosys, below | Estimated |
| ALU: 407 to 479 LUTs, 17 `CARRY4`, 0 flip-flops | Yosys, below | Estimated |

Per-test results are in [regfile-alu-results.csv](regfile-alu-results.csv). The missed line is the ALU's
`default` branch, explained in the [acceptance criteria](../../../acceptance-criteria.md#ac-5-coverage-method).

The Yosys figures are pre-layout estimates from versions 0.33 and 0.72, with sources converted by sv2v
0.0.13:

```bash
sv2v rtl/common/rv32_pkg.sv rtl/core/alu.sv > alu.v
yosys -p "read_verilog alu.v; synth_xilinx -family xc7 -flatten -noiopad -noclkbuf -top alu; stat -tech xilinx"
```

No timing figure exists. That needs Vivado, starting in Phase 5.

## Datapath waveforms

Loads and stores hold both stages while `stall` is high:

![Load stall](load-stall.svg)

The jump at `8000000c` discards the instruction at `80000010`, whose `ex_valid` is low:

![Jump flush](jump-flush.svg)
