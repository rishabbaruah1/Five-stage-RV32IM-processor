# Register file

- **File:** `rtl/core/regfile.sv` (written with AI assistance)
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
| RF-7 | It should fit the FPGA's small LUT-based RAM, not about 1,000 separate flip-flops | Synthesis check |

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

## Design questions

1. **Why is there no write-to-read bypass?** In `addi x5, x5, 1` the value written depends on the value
   read. A bypass would connect the ALU output back to its own input in the same cycle, which is a
   combinational loop.
2. **Why LUT RAM and not block RAM?** Block RAM needs a clock edge to read. This core reads, computes and
   writes back in one cycle, so the read must be combinational.
3. **Why is there no reset?** LUT RAM has no reset input. Adding one would move the contents into
   flip-flops (see the size table), and software sets registers before using them anyway.
4. **Why force x0 on the read side?** Blocking writes to x0 is not enough on its own, because the memory
   contents are undefined at power-up. Forcing the read to zero is sufficient by itself.

## Size

Estimated with Yosys for the 7-series, before placement and routing. This is not a Vivado result.

| Version | LUTs | Flip-flops |
| --- | --- | --- |
| This design: 12 `RAM32M` (48 LUTs) plus 64 LUTs for x0 | 112 | 0 |
| Same design with a reset added, for comparison | 825 | 992 |

Yosys 0.33 and 0.72 agree on the first row. The second row is from 0.72.
