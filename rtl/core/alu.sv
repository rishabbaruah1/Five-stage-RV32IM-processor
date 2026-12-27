// Arithmetic logic unit: every RV32I arithmetic, logic and shift result, plus
// the comparisons that branches use. Purely combinational.
//
// The comparison outputs depend only on a_i and b_i, so a branch decision does
// not wait for op_i to be decoded.
// Requirements: docs/modules/alu.md
module alu (
    input  rv32_pkg::alu_op_e         op_i,
    input  logic [rv32_pkg::XLEN-1:0] a_i,
    input  logic [rv32_pkg::XLEN-1:0] b_i,
    output logic [rv32_pkg::XLEN-1:0] result_o,
    // Comparison of a_i with b_i, valid for every op_i
    output logic                      eq_o,  // equal
    output logic                      lt_o,  // less than, signed
    output logic                      ltu_o  // less than, unsigned
);
  import rv32_pkg::*;

  // One subtractor serves SUB and both less-than comparisons. The extra top bit
  // is the borrow: it is 1 exactly when a < b as unsigned numbers.
  logic [XLEN:0] diff;
  assign diff = {1'b0, a_i} - {1'b0, b_i};

  assign eq_o  = (a_i == b_i);
  assign ltu_o = diff[XLEN];
  // With equal signs the subtraction cannot overflow, so the borrow is also the
  // signed answer. With different signs, the negative operand is the smaller.
  assign lt_o  = (a_i[XLEN-1] == b_i[XLEN-1]) ? diff[XLEN] : a_i[XLEN-1];

  // RV32I uses only the low five bits of the shift amount.
  localparam int unsigned SHAMT_W = $clog2(XLEN);
  logic [SHAMT_W-1:0] shamt;
  assign shamt = b_i[SHAMT_W-1:0];

  always_comb begin
    case (op_i)
      ALU_ADD:  result_o = a_i + b_i;
      ALU_SUB:  result_o = diff[XLEN-1:0];
      ALU_SLL:  result_o = a_i << shamt;
      ALU_SLT:  result_o = XLEN'(lt_o);
      ALU_SLTU: result_o = XLEN'(ltu_o);
      ALU_XOR:  result_o = a_i ^ b_i;
      ALU_SRL:  result_o = a_i >> shamt;
      // >>> copies the sign bit only when its left operand is signed.
      ALU_SRA:  result_o = $signed(a_i) >>> shamt;
      ALU_OR:   result_o = a_i | b_i;
      ALU_AND:  result_o = a_i & b_i;
      // Unlisted codes are never sent. Assigning a value avoids latches.
      default:  result_o = '0;
    endcase
  end

endmodule
