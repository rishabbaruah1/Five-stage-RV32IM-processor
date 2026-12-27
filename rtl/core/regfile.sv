// Register file. Requirements: docs/modules/regfile.md
//
// STUB: the outputs are tied to zero so that the testbench builds and fails.
// Replace this comment with your own header: purpose, timing, design choice.

// STUB: delete the next line first. It hides warnings about unused inputs.
// verilator lint_off UNUSEDSIGNAL

module regfile (
    input  logic                            clk_i,
    // Read port 1
    input  logic [rv32_pkg::REG_ADDR_W-1:0] rs1_addr_i,
    output logic [      rv32_pkg::XLEN-1:0] rs1_data_o,
    // Read port 2
    input  logic [rv32_pkg::REG_ADDR_W-1:0] rs2_addr_i,
    output logic [      rv32_pkg::XLEN-1:0] rs2_data_o,
    // Write port
    input  logic                            we_i,
    input  logic [rv32_pkg::REG_ADDR_W-1:0] rd_addr_i,
    input  logic [      rv32_pkg::XLEN-1:0] rd_data_i
);

  assign rs1_data_o = '0;  // STUB
  assign rs2_data_o = '0;  // STUB

endmodule
