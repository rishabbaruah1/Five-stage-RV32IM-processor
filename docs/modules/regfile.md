# Register file

- **File:** `rtl/core/regfile.sv` (written by the project owner)
- **Tests:** suite `U-RF`, 4 tests in `tb/unit/regfile_tb.sv`
- **Purpose:** holds registers x0 to x31. In one clock cycle the execute stage reads two registers,
  computes a result and writes it back.

## Interface

| Port | Direction | Width | Meaning |
| --- | --- | --- | --- |
| `clk_i` | in | 1 | Clock |
| `rs1_addr_i` | in | 5 | Register to read on port 1 |
| `rs1_data_o` | out | 32 | Its value |
| `rs2_addr_i` | in | 5 | Register to read on port 2 |
| `rs2_data_o` | out | 32 | Its value |
| `we_i` | in | 1 | Write enable |
| `rd_addr_i` | in | 5 | Register to write |
| `rd_data_i` | in | 32 | Value to write |

Widths come from `rv32_pkg`. Do not change the port names or widths; the testbench and the core use them.

## Requirements

| ID | Requirement | Checked by |
| --- | --- | --- |
| RF-1 | A register is written at the rising clock edge when `we_i` is 1 | `U-RF-01`, `U-RF-04` |
| RF-2 | Nothing changes when `we_i` is 0 | `U-RF-02` |
| RF-3 | Both reads are combinational and independent of each other | `U-RF-01`, `U-RF-04` |
| RF-4 | x0 always reads as zero, before and after any write to it | `U-RF-03` |
| RF-5 | A read of the register being written returns the old value until the clock edge | `U-RF-04` |
| RF-6 | No reset. x1 to x31 are undefined until written | Design review |
| RF-7 | It should fit the FPGA's small LUT-based RAM, not 1,024 separate flip-flops | Synthesis check |

### Timing of RF-5

`x5` holds `OLD`. One instruction reads and writes `x5`, as `addi x5, x5, 1` does.

```text
             |<---- cycle N ---->|<--- cycle N+1 --->|
clk          /~~~~~~~~~\_________/~~~~~~~~~\_________/
                                 ^
                                 x5 is written at this edge
rs1_addr     |=================== 5 =================|
rd_addr      |======== 5 ========|
we           |~~~~~~~~~~~~~~~~~~~|___________________|
rs1_data     |======= OLD =======|======= NEW =======|
```

## Questions to answer before writing it

1. In `addi x5, x5, 1` the new value depends on the value being read. If the register file passed
   `rd_data_i` straight to `rs1_data_o`, what loop would that create through the ALU?
2. FPGA block RAM needs a clock edge to read. LUT RAM does not. Which one can meet RF-3?
3. LUT RAM has no reset input. What would adding a reset cost, and who should initialize registers instead?
4. There are two ways to make x0 zero: block the write, or force the read. The memory contents are random
   at power-up in these tests. Which way is sufficient on its own?

## Definition of done

- `make test TEST=U-RF` passes all 4 tests, with no lint waivers left in the file.
- The header comment explains the purpose, read and write timing, and why there is no reset.
- You can answer the four questions above without notes.
