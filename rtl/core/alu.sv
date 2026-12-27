// Arithmetic logic unit. Requirements: docs/modules/alu.md
//
// STUB: the outputs are tied to zero so that the testbench builds and fails.
// Replace this comment with your own header: purpose, timing, design choice.

// STUB: delete the next line first. It hides warnings about unused inputs.
// verilator lint_off UNUSEDSIGNAL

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

  assign result_o = '0;  // STUB
  assign eq_o  = 1'b0;   // STUB
  assign lt_o  = 1'b0;   // STUB
  assign ltu_o = 1'b0;   // STUB

endmodule
