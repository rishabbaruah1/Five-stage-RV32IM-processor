# ALU

- **File:** `rtl/core/alu.sv` (written by the project owner)
- **Tests:** suite `U-ALU`, 12 tests in `tb/unit/alu_tb.sv`
- **Purpose:** computes the result of every RV32I arithmetic, logic and shift instruction, and compares
  its two inputs for branches. It is purely combinational: no clock and no stored state.

## Interface

| Port | Direction | Width | Meaning |
| --- | --- | --- | --- |
| `op_i` | in | `alu_op_e` | Operation |
| `a_i` | in | 32 | First operand |
| `b_i` | in | 32 | Second operand, or shift amount |
| `result_o` | out | 32 | Result |
| `eq_o` | out | 1 | `a_i` equals `b_i` |
| `lt_o` | out | 1 | `a_i` is less than `b_i`, signed |
| `ltu_o` | out | 1 | `a_i` is less than `b_i`, unsigned |

`alu_op_e` is defined in `rtl/common/rv32_pkg.sv`. Do not change the port names or widths.

## Requirements

| ID | Operation | `result_o` | Checked by |
| --- | --- | --- | --- |
| ALU-1 | `ALU_ADD` | Sum, low 32 bits | `U-ALU-01` |
| ALU-2 | `ALU_SUB` | a minus b, low 32 bits | `U-ALU-02` |
| ALU-3 | `ALU_AND`, `ALU_OR`, `ALU_XOR` | Bitwise result | `U-ALU-03` to `05` |
| ALU-4 | `ALU_SLL` | a shifted left, zeros shifted in | `U-ALU-06` |
| ALU-5 | `ALU_SRL` | a shifted right, zeros shifted in | `U-ALU-07` |
| ALU-6 | `ALU_SRA` | a shifted right, copies of bit 31 shifted in | `U-ALU-08` |
| ALU-7 | `ALU_SLT` | 1 if a is less than b as signed numbers, otherwise 0 | `U-ALU-09` |
| ALU-8 | `ALU_SLTU` | 1 if a is less than b as unsigned numbers, otherwise 0 | `U-ALU-10` |
| ALU-9 | All shifts | Only `b_i[4:0]` is the shift amount; the other bits are ignored | `U-ALU-06` to `08` |
| ALU-10 | All | `eq_o`, `lt_o` and `ltu_o` depend only on `a_i` and `b_i`, never on `op_i` | `U-ALU-11` |
| ALU-11 | All | No latches: every output has a value for every input, including unlisted codes | Lint |

`U-ALU-12` repeats ALU-1 to ALU-9 with 2,000 random vectors per seed against a separate model.

### Why the comparison outputs exist

A branch compares two registers in the same cycle that its target address is computed. The flags let the
core make that decision without selecting an ALU operation first, on what is expected to be the longest
timing path in the design. All six branch types can be built from these three flags.

## Worked examples

| Operation | a | b | Result |
| --- | --- | --- | --- |
| `ALU_SUB` | `0x0000_0003` | `0x0000_0005` | `0xFFFF_FFFE` |
| `ALU_SRL` | `0x8000_0000` | `4` | `0x0800_0000` |
| `ALU_SRA` | `0x8000_0000` | `4` | `0xF800_0000` |
| `ALU_SLL` | `0x89AB_CDEF` | `0xFFFF_FFE4` | `0x9ABC_DEF0`, a shift by 4 |
| `ALU_SLT` | `0xFFFF_FFFF` | `1` | `1`, because -1 < 1 |
| `ALU_SLTU` | `0xFFFF_FFFF` | `1` | `0` |

## Questions to answer before writing it

1. SystemVerilog `logic` vectors are unsigned by default. What does that mean for `<` and `>>>`?
2. Why is the sign bit of a - b not a correct signed comparison? Try `0x7FFF_FFFF` and `0x8000_0000`.
3. `op_i` has 16 possible codes and 10 are named. What hardware appears if a combinational block does not
   assign an output for the other 6?
4. How does each of `beq`, `bne`, `blt`, `bge`, `bltu` and `bgeu` use the three flags?

## Definition of done

- `make test TEST=U-ALU` passes all 12 tests, with no lint waivers left in the file.
- The header comment explains the purpose and any design choice that is not obvious.
- You can answer the four questions above without notes.
