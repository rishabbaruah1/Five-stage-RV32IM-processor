// Register file: x0 to x31, two combinational read ports and one write port.
//
// Timing: a write happens at the rising clock edge. Until that edge, a read of
// the same register returns the old value. There is deliberately no bypass from
// rd_data_i to the read ports: the execute stage reads, computes and writes in
// one cycle, so a bypass would form a combinational loop through the ALU.
//
// There is no reset. LUT RAM cannot be reset, and a reset would force the
// contents into about 1,000 flip-flops. Startup code initializes registers.
// Requirements: docs/modules/regfile.md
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

  localparam int unsigned REG_COUNT = 1 << rv32_pkg::REG_ADDR_W;

  // Block RAM needs a clock edge to read, so only LUT RAM meets the read timing.
  (* ram_style = "distributed" *)
  logic [rv32_pkg::XLEN-1:0] regs[REG_COUNT];

  always_ff @(posedge clk_i) begin
    if (we_i) begin
      regs[rd_addr_i] <= rd_data_i;
    end
  end

  // x0 is forced to zero on the read side. Blocking writes to it would not be
  // enough, because the memory contents are undefined at power-up.
  assign rs1_data_o = (rs1_addr_i == '0) ? '0 : regs[rs1_addr_i];
  assign rs2_data_o = (rs2_addr_i == '0) ? '0 : regs[rs2_addr_i];

endmodule
