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

  // Trap causes, as numbered by the privileged specification
  localparam logic [4:0] EXC_INSTR_MISALIGNED = 5'd0;
  localparam logic [4:0] EXC_INSTR_FAULT      = 5'd1;
  localparam logic [4:0] EXC_ILLEGAL          = 5'd2;
  localparam logic [4:0] EXC_BREAKPOINT       = 5'd3;
  localparam logic [4:0] EXC_LOAD_MISALIGNED  = 5'd4;
  localparam logic [4:0] EXC_LOAD_FAULT       = 5'd5;
  localparam logic [4:0] EXC_STORE_MISALIGNED = 5'd6;
  localparam logic [4:0] EXC_STORE_FAULT      = 5'd7;
  localparam logic [4:0] EXC_ECALL_M          = 5'd11;
  // Interrupt numbers are also the bit positions in mie and mip.
  localparam logic [4:0] IRQ_SOFTWARE = 5'd3;
  localparam logic [4:0] IRQ_TIMER    = 5'd7;
  localparam logic [4:0] IRQ_EXTERNAL = 5'd11;

  // Control and status register addresses
  localparam logic [11:0] CSR_MSTATUS       = 12'h300;
  localparam logic [11:0] CSR_MISA          = 12'h301;
  localparam logic [11:0] CSR_MIE           = 12'h304;
  localparam logic [11:0] CSR_MTVEC         = 12'h305;
  localparam logic [11:0] CSR_MSTATUSH      = 12'h310;
  localparam logic [11:0] CSR_MCOUNTINHIBIT = 12'h320;
  localparam logic [11:0] CSR_MSCRATCH      = 12'h340;
  localparam logic [11:0] CSR_MEPC          = 12'h341;
  localparam logic [11:0] CSR_MCAUSE        = 12'h342;
  localparam logic [11:0] CSR_MTVAL         = 12'h343;
  localparam logic [11:0] CSR_MIP           = 12'h344;
  localparam logic [11:0] CSR_MCYCLE        = 12'hB00;
  localparam logic [11:0] CSR_MINSTRET      = 12'hB02;
  localparam logic [11:0] CSR_MCYCLEH       = 12'hB80;
  localparam logic [11:0] CSR_MINSTRETH     = 12'hB82;
  localparam logic [11:0] CSR_MVENDORID     = 12'hF11;
  localparam logic [11:0] CSR_MARCHID       = 12'hF12;
  localparam logic [11:0] CSR_MIMPID        = 12'hF13;
  localparam logic [11:0] CSR_MHARTID       = 12'hF14;
  localparam logic [11:0] CSR_MCONFIGPTR    = 12'hF15;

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
    logic        addr_rs1;   // the address is rs1 + imm, not pc + imm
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
