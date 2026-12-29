// Unit tests for the instruction decoder (suite U-DEC).
module decoder_tb;
  import tb_pkg::*;
  import rv32_pkg::*;

  localparam time SETTLE = 1ns;
  localparam int unsigned RANDOM_VECTORS = 500;
  localparam int unsigned LEGALITY_VECTORS = 50000;

  logic [31:0] instr;
  decoded_t    dec;

  decoder dut (.instr_i(instr), .dec_o(dec));

  task automatic decode(input logic [31:0] value);
    instr = value;
    #SETTLE;
  endtask

  task automatic check(input string what, input logic [31:0] got, input logic [31:0] want);
    check_eq($sformatf("0x%08x %s", instr, what), got, want);
  endtask

  // Encoders for each instruction format, following the ISA manual's layout.
  function automatic logic [31:0] enc_r(input logic [6:0] f7, input logic [2:0] f3,
                                        input logic [6:0] op);
    logic [14:0] regs;
    regs = 15'($urandom);
    return {f7, regs[14:5], f3, regs[4:0], op};
  endfunction

  function automatic logic [31:0] enc_i(input logic [11:0] imm, input logic [2:0] f3,
                                        input logic [6:0] op);
    logic [9:0] regs;
    regs = 10'($urandom);
    return {imm, regs[9:5], f3, regs[4:0], op};
  endfunction

  // Signed ranges, so that both signs appear.
  function automatic int random_signed(input int unsigned bits);
    int value;
    value = int'($urandom);
    return value >>> (32 - bits);
  endfunction

  task automatic test_imm_i();
    logic signed [31:0] want;
    repeat (RANDOM_VECTORS) begin
      want = random_signed(12);
      decode(enc_i(want[11:0], 3'b000, OP_IMM));
      check("I immediate", dec.imm, want);
    end
  endtask

  task automatic test_imm_s();
    logic signed [31:0] want;
    repeat (RANDOM_VECTORS) begin
      want = random_signed(12);
      decode({want[11:5], 10'($urandom), 3'b010, want[4:0], OP_STORE});
      check("S immediate", dec.imm, want);
    end
  endtask

  task automatic test_imm_b();
    logic signed [31:0] want;
    repeat (RANDOM_VECTORS) begin
      want = random_signed(12) * 2;
      decode({want[12], want[10:5], 10'($urandom), 3'b000, want[4:1], want[11], OP_BRANCH});
      check("B immediate", dec.imm, want);
    end
  endtask

  task automatic test_imm_u();
    logic [31:0] want;
    repeat (RANDOM_VECTORS) begin
      want = {20'($urandom), 12'b0};
      decode({want[31:12], 5'($urandom), $urandom_range(1) == 1 ? OP_LUI : OP_AUIPC});
      check("U immediate", dec.imm, want);
      check("immediate operand", 32'(dec.alu_b_imm), 1);
      check("operation", 32'(dec.alu_op), 32'(ALU_ADD));
      check("first operand", 32'(dec.alu_a_sel),
            32'(instr[6:0] == OP_LUI ? ALU_A_ZERO : ALU_A_PC));
    end
  endtask

  task automatic test_imm_j();
    logic signed [31:0] want;
    repeat (RANDOM_VECTORS) begin
      want = random_signed(20) * 2;
      decode({want[20], want[10:1], want[11], want[19:12], 5'($urandom), OP_JAL});
      check("J immediate", dec.imm, want);
    end
  endtask

  task automatic check_alu(input logic [31:0] value, input alu_op_e want, input logic use_imm);
    decode(value);
    check("legal", 32'(dec.illegal), 0);
    check("operation", 32'(dec.alu_op), 32'(want));
    check("immediate operand", 32'(dec.alu_b_imm), 32'(use_imm));
    check("first operand", 32'(dec.alu_a_sel), 32'(ALU_A_RS1));
    check("writes rd", 32'(dec.rd_we), 1);
    check("result source", 32'(dec.wb_sel), 32'(WB_ALU));
  endtask

  task automatic test_arithmetic();
    check_alu(enc_r(7'h00, 3'd0, OP_REG), ALU_ADD, 1'b0);
    check_alu(enc_r(7'h20, 3'd0, OP_REG), ALU_SUB, 1'b0);
    check_alu(enc_r(7'h00, 3'd1, OP_REG), ALU_SLL, 1'b0);
    check_alu(enc_r(7'h00, 3'd2, OP_REG), ALU_SLT, 1'b0);
    check_alu(enc_r(7'h00, 3'd3, OP_REG), ALU_SLTU, 1'b0);
    check_alu(enc_r(7'h00, 3'd4, OP_REG), ALU_XOR, 1'b0);
    check_alu(enc_r(7'h00, 3'd5, OP_REG), ALU_SRL, 1'b0);
    check_alu(enc_r(7'h20, 3'd5, OP_REG), ALU_SRA, 1'b0);
    check_alu(enc_r(7'h00, 3'd6, OP_REG), ALU_OR, 1'b0);
    check_alu(enc_r(7'h00, 3'd7, OP_REG), ALU_AND, 1'b0);
    // Bit 30 of a negative immediate must not turn ADDI into SUB.
    check_alu(enc_i(12'hFFF, 3'd0, OP_IMM), ALU_ADD, 1'b1);
    check_alu(enc_i(12'h7FF, 3'd2, OP_IMM), ALU_SLT, 1'b1);
    check_alu(enc_i(12'hFFF, 3'd3, OP_IMM), ALU_SLTU, 1'b1);
    check_alu(enc_i(12'hFFF, 3'd4, OP_IMM), ALU_XOR, 1'b1);
    check_alu(enc_i(12'hFFF, 3'd6, OP_IMM), ALU_OR, 1'b1);
    check_alu(enc_i(12'hFFF, 3'd7, OP_IMM), ALU_AND, 1'b1);
    check_alu(enc_i({7'h00, 5'd31}, 3'd1, OP_IMM), ALU_SLL, 1'b1);
    check_alu(enc_i({7'h00, 5'd31}, 3'd5, OP_IMM), ALU_SRL, 1'b1);
    check_alu(enc_i({7'h20, 5'd31}, 3'd5, OP_IMM), ALU_SRA, 1'b1);
  endtask

  task automatic check_memory(input logic [31:0] value, input logic want_load,
                              input mem_size_e want_size, input logic want_unsigned);
    decode(value);
    check("load", 32'(dec.load), 32'(want_load));
    check("store", 32'(dec.store), 32'(!want_load));
    check("size", 32'(dec.mem_size), 32'(want_size));
    if (want_load) check("unsigned", 32'(dec.mem_unsigned), 32'(want_unsigned));
    check("writes rd", 32'(dec.rd_we), 32'(want_load));
    check("address starts from rs1", 32'(dec.addr_rs1), 1);
    if (want_load) check("result source", 32'(dec.wb_sel), 32'(WB_MEM));
  endtask

  task automatic test_memory();
    check_memory(enc_i(12'd4, 3'd0, OP_LOAD), 1'b1, SIZE_BYTE, 1'b0);
    check_memory(enc_i(12'd4, 3'd1, OP_LOAD), 1'b1, SIZE_HALF, 1'b0);
    check_memory(enc_i(12'd4, 3'd2, OP_LOAD), 1'b1, SIZE_WORD, 1'b0);
    check_memory(enc_i(12'd4, 3'd4, OP_LOAD), 1'b1, SIZE_BYTE, 1'b1);
    check_memory(enc_i(12'd4, 3'd5, OP_LOAD), 1'b1, SIZE_HALF, 1'b1);
    check_memory(enc_i(12'd4, 3'd0, OP_STORE), 1'b0, SIZE_BYTE, 1'b0);
    check_memory(enc_i(12'd4, 3'd1, OP_STORE), 1'b0, SIZE_HALF, 1'b0);
    check_memory(enc_i(12'd4, 3'd2, OP_STORE), 1'b0, SIZE_WORD, 1'b0);
  endtask

  // {branch, jal, jalr, rd_we}
  task automatic check_control(input logic [31:0] value, input logic [3:0] want);
    decode(value);
    check("legal", 32'(dec.illegal), 0);
    check("branch, jal, jalr, rd_we", 32'({dec.branch, dec.jal, dec.jalr, dec.rd_we}), 32'(want));
    if (dec.rd_we) check("link value", 32'(dec.wb_sel), 32'(WB_PC4));
    check("target starts from rs1", 32'(dec.addr_rs1), 32'(dec.jalr));
  endtask

  task automatic test_control_flow();
    check_control(enc_i(12'd8, 3'd0, OP_BRANCH), 4'b1000);
    check_control(enc_i(12'd8, 3'd1, OP_BRANCH), 4'b1000);
    check_control(enc_i(12'd8, 3'd4, OP_BRANCH), 4'b1000);
    check_control(enc_i(12'd8, 3'd5, OP_BRANCH), 4'b1000);
    check_control(enc_i(12'd8, 3'd6, OP_BRANCH), 4'b1000);
    check_control(enc_i(12'd8, 3'd7, OP_BRANCH), 4'b1000);
    check_control(enc_i(12'd8, 3'd0, OP_JAL), 4'b0101);
    check_control(enc_i(12'd8, 3'd0, OP_JALR), 4'b0011);
  endtask

  task automatic test_system();
    csr_op_e want_op[4] = '{CSR_NONE, CSR_WRITE, CSR_SET, CSR_CLEAR};
    for (int unsigned f3 = 1; f3 < 8; f3++) begin
      if (f3 == 4) continue;
      decode(enc_i(12'h340, 3'(f3), OP_SYSTEM));
      check("CSR operation", 32'(dec.csr_op), 32'(want_op[f3[1:0]]));
      check("CSR immediate", 32'(dec.csr_use_imm), 32'(f3 > 4));
      check("CSR result", 32'({dec.rd_we, dec.wb_sel}), 32'({1'b1, WB_CSR}));
    end
    // {ecall, ebreak, mret, wfi, fence_i}
    decode(32'h0000_0073);
    check("ECALL", 32'({dec.ecall, dec.ebreak, dec.mret, dec.wfi, dec.fence_i}), 'b10000);
    decode(32'h0010_0073);
    check("EBREAK", 32'({dec.ecall, dec.ebreak, dec.mret, dec.wfi, dec.fence_i}), 'b01000);
    decode(32'h3020_0073);
    check("MRET", 32'({dec.ecall, dec.ebreak, dec.mret, dec.wfi, dec.fence_i}), 'b00100);
    decode(32'h1050_0073);
    check("WFI", 32'({dec.ecall, dec.ebreak, dec.mret, dec.wfi, dec.fence_i}), 'b00010);
    decode(32'h0000_100F);
    check("FENCE.I", 32'({dec.ecall, dec.ebreak, dec.mret, dec.wfi, dec.fence_i}), 'b00001);
    decode(32'h0FF0_000F);
    check("FENCE does nothing", 32'({dec.illegal, dec.rd_we, dec.fence_i}), 0);
  endtask

  // The ISA manual's mask and match pairs, independent of the decoder's logic.
  function automatic logic is_legal(input logic [31:0] i);
    return ((i & 32'h7F) inside {32'h37, 32'h17, 32'h6F}) ||
           ((i & 32'h707F) inside {32'h67, 32'h63, 32'h1063, 32'h4063, 32'h5063, 32'h6063, 32'h7063,
                                   32'h03, 32'h1003, 32'h2003, 32'h4003, 32'h5003,
                                   32'h23, 32'h1023, 32'h2023,
                                   32'h13, 32'h2013, 32'h3013, 32'h4013, 32'h6013, 32'h7013,
                                   32'h0F, 32'h100F,
                                   32'h1073, 32'h2073, 32'h3073, 32'h5073, 32'h6073, 32'h7073}) ||
           ((i & 32'hFE00_707F) inside {32'h1013, 32'h5013, 32'h4000_5013,
                                        32'h33, 32'h4000_0033, 32'h1033, 32'h2033, 32'h3033,
                                        32'h4033, 32'h5033, 32'h4000_5033, 32'h6033,
                                        32'h7033}) ||
           (i inside {32'h0000_0073, 32'h0010_0073, 32'h3020_0073, 32'h1050_0073});
  endfunction

  // Random words are mostly illegal, so most vectors start from a real opcode
  // and a likely funct7.
  task automatic test_illegal();
    logic [6:0] opcodes[11] = '{OP_LOAD, OP_MISC_MEM, OP_IMM, OP_AUIPC, OP_STORE, OP_REG, OP_LUI,
                                OP_BRANCH, OP_JALR, OP_JAL, OP_SYSTEM};
    logic [31:0] value;
    repeat (LEGALITY_VECTORS) begin
      value = $urandom;
      if ($urandom_range(9) != 0) value[6:0] = opcodes[$urandom_range(10)];
      case ($urandom_range(3))
        0:       value[31:25] = 7'h00;
        1:       value[31:25] = 7'h20;
        2:       value[31:25] = 7'h01;  // multiply and divide, not implemented
        default: ;
      endcase
      decode(value);
      check("illegal", 32'(dec.illegal), 32'(!is_legal(value)));
      if (dec.illegal) begin
        check("no side effects", 32'({dec.rd_we, dec.branch, dec.jal, dec.jalr, dec.load, dec.store,
              dec.csr_op, dec.ecall, dec.ebreak, dec.mret, dec.wfi, dec.fence_i}), 0);
      end
    end
    decode(32'h0000_0000);
    check("all zeros is illegal", 32'(dec.illegal), 1);
    decode(32'hFFFF_FFFF);
    check("all ones is illegal", 32'(dec.illegal), 1);
  endtask

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    case (case_name)
      "imm_i":        test_imm_i();
      "imm_s":        test_imm_s();
      "imm_b":        test_imm_b();
      "imm_u":        test_imm_u();
      "imm_j":        test_imm_j();
      "arithmetic":   test_arithmetic();
      "memory":       test_memory();
      "control_flow": test_control_flow();
      "system":       test_system();
      "illegal":      test_illegal();
      default:        $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(0);
  end

endmodule
