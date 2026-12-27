// Constants and types shared by the processor RTL and its testbenches.
package rv32_pkg;

  // A unit test that needs only some of these must still build without warnings.
  // verilator lint_off UNUSEDPARAM
  localparam int unsigned XLEN = 32;       // register and data width
  localparam int unsigned REG_ADDR_W = 5;  // 32 registers, x0 to x31
  // verilator lint_on UNUSEDPARAM

  // The encoding is {instruction bit 30, funct3} of the RV32I register-register
  // instructions, so the decoder can pass those bits on instead of translating
  // them. The six unlisted codes are never sent to the ALU.
  typedef enum logic [3:0] {
    ALU_ADD  = 4'b0_000,
    ALU_SUB  = 4'b1_000,
    ALU_SLL  = 4'b0_001,
    ALU_SLT  = 4'b0_010,
    ALU_SLTU = 4'b0_011,
    ALU_XOR  = 4'b0_100,
    ALU_SRL  = 4'b0_101,
    ALU_SRA  = 4'b1_101,
    ALU_OR   = 4'b0_110,
    ALU_AND  = 4'b0_111
  } alu_op_e;

endpackage
