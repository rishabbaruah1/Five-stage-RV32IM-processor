// Constants and types shared by the processor RTL and its testbenches.
package rv32_pkg;

  // A unit test that needs only some of these must still build without warnings.
  // verilator lint_off UNUSEDPARAM
  localparam int unsigned XLEN = 32;       // register and data width
  localparam int unsigned REG_ADDR_W = 5;  // 32 registers, x0 to x31

  // Major opcodes, instruction bits 6:0
  localparam logic [6:0] OP_LOAD     = 7'h03;
  localparam logic [6:0] OP_MISC_MEM = 7'h0F;
  localparam logic [6:0] OP_IMM      = 7'h13;
  localparam logic [6:0] OP_AUIPC    = 7'h17;
  localparam logic [6:0] OP_STORE    = 7'h23;
  localparam logic [6:0] OP_REG      = 7'h33;
  localparam logic [6:0] OP_LUI      = 7'h37;
  localparam logic [6:0] OP_BRANCH   = 7'h63;
  localparam logic [6:0] OP_JALR     = 7'h67;
  localparam logic [6:0] OP_JAL      = 7'h6F;
  localparam logic [6:0] OP_SYSTEM   = 7'h73;

  // SYSTEM instructions with no operands are matched as whole words.
  localparam logic [31:0] INSTR_ECALL  = 32'h0000_0073;
  localparam logic [31:0] INSTR_EBREAK = 32'h0010_0073;
  localparam logic [31:0] INSTR_WFI    = 32'h1050_0073;
  localparam logic [31:0] INSTR_MRET   = 32'h3020_0073;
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

  typedef enum logic [1:0] { ALU_A_RS1, ALU_A_PC, ALU_A_ZERO } alu_a_sel_e;

  // Source of the value written to the destination register
  typedef enum logic [1:0] { WB_ALU, WB_MEM, WB_PC4, WB_CSR } wb_sel_e;

  // Encoded as funct3[1:0] of the load and store instructions
  typedef enum logic [1:0] { SIZE_BYTE = 2'd0, SIZE_HALF = 2'd1, SIZE_WORD = 2'd2 } mem_size_e;

  // Encoded as funct3[1:0] of the CSR instructions
  typedef enum logic [1:0] {
    CSR_NONE = 2'd0, CSR_WRITE = 2'd1, CSR_SET = 2'd2, CSR_CLEAR = 2'd3
  } csr_op_e;

  // Everything the execute stage needs to know about one instruction. When
  // illegal is set, every signal that changes state is zero.
  typedef struct packed {
    logic        illegal;
    alu_op_e     alu_op;
    alu_a_sel_e  alu_a_sel;
    logic        alu_b_imm;  // second ALU operand is imm, not rs2
    logic [31:0] imm;
    logic        rd_we;
    wb_sel_e     wb_sel;
    logic        branch;
    logic        jal;
    logic        jalr;
    logic        load;
    logic        store;
    mem_size_e   mem_size;
    logic        mem_unsigned;
    csr_op_e     csr_op;
    logic        csr_use_imm;
    logic        ecall;
    logic        ebreak;
    logic        mret;
    logic        wfi;
    logic        fence_i;
  } decoded_t;

endpackage
