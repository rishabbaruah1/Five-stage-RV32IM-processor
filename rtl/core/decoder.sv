// Instruction decoder for RV32I, Zicsr and Zifencei. Purely combinational.
//
// Every encoding that is not explicitly recognized is illegal, including
// reserved funct3 and funct7 values. CSR addresses are checked in csr.sv.
module decoder (
    input  logic [31:0]        instr_i,
    output rv32_pkg::decoded_t dec_o
);
  import rv32_pkg::*;

  logic [6:0] opcode;
  logic [2:0] funct3;
  logic [6:0] funct7;
  assign opcode = instr_i[6:0];
  assign funct3 = instr_i[14:12];
  assign funct7 = instr_i[31:25];

  logic [31:0] imm_i, imm_s, imm_b, imm_u, imm_j;
  assign imm_i = {{20{instr_i[31]}}, instr_i[31:20]};
  assign imm_s = {{20{instr_i[31]}}, instr_i[31:25], instr_i[11:7]};
  assign imm_b = {{19{instr_i[31]}}, instr_i[31], instr_i[7], instr_i[30:25], instr_i[11:8], 1'b0};
  assign imm_u = {instr_i[31:12], 12'b0};
  assign imm_j = {{11{instr_i[31]}}, instr_i[31], instr_i[19:12], instr_i[20], instr_i[30:21],
                  1'b0};

  always_comb begin
    dec_o              = '0;
    dec_o.imm          = imm_i;
    dec_o.mem_size     = mem_size_e'(funct3[1:0]);
    dec_o.mem_unsigned = funct3[2];

    case (opcode)
      OP_LUI: begin
        dec_o.rd_we     = 1'b1;
        dec_o.alu_a_sel = ALU_A_ZERO;
        dec_o.alu_b_imm = 1'b1;
        dec_o.imm       = imm_u;
      end

      OP_AUIPC: begin
        dec_o.rd_we     = 1'b1;
        dec_o.alu_a_sel = ALU_A_PC;
        dec_o.alu_b_imm = 1'b1;
        dec_o.imm       = imm_u;
      end

      OP_JAL: begin
        dec_o.jal    = 1'b1;
        dec_o.rd_we  = 1'b1;
        dec_o.wb_sel = WB_PC4;
        dec_o.imm    = imm_j;
      end

      OP_JALR: begin
        dec_o.illegal   = (funct3 != 3'b000);
        dec_o.jalr      = 1'b1;
        dec_o.rd_we     = 1'b1;
        dec_o.wb_sel    = WB_PC4;
        dec_o.alu_b_imm = 1'b1;
      end

      OP_BRANCH: begin
        dec_o.illegal = (funct3[2:1] == 2'b01);
        dec_o.branch  = 1'b1;
        dec_o.imm     = imm_b;
      end

      OP_LOAD: begin
        dec_o.illegal   = (funct3[1:0] == 2'b11) || (funct3 == 3'b110);
        dec_o.load      = 1'b1;
        dec_o.rd_we     = 1'b1;
        dec_o.wb_sel    = WB_MEM;
        dec_o.alu_b_imm = 1'b1;
      end

      OP_STORE: begin
        dec_o.illegal   = (funct3 > 3'b010);
        dec_o.store     = 1'b1;
        dec_o.alu_b_imm = 1'b1;
        dec_o.imm       = imm_s;
      end

      OP_IMM: begin
        dec_o.rd_we     = 1'b1;
        dec_o.alu_b_imm = 1'b1;
        dec_o.alu_op    = alu_op_e'({1'b0, funct3});
        // Shifts reuse the upper immediate bits as funct7. Bit 30 selects SRAI.
        // For ADDI and the rest it is just an immediate bit and must not select SUB.
        if (funct3 == 3'b001) begin
          dec_o.illegal = (funct7 != 7'h00);
        end else if (funct3 == 3'b101) begin
          dec_o.alu_op  = alu_op_e'({instr_i[30], funct3});
          dec_o.illegal = (funct7 != 7'h00) && (funct7 != 7'h20);
        end
      end

      OP_REG: begin
        dec_o.rd_we   = 1'b1;
        dec_o.alu_op  = alu_op_e'({instr_i[30], funct3});
        dec_o.illegal = !((funct7 == 7'h00) ||
                          ((funct7 == 7'h20) && ((funct3 == 3'b000) || (funct3 == 3'b101))));
      end

      // FENCE needs no action: there is one hart, and each memory access
      // completes before the next instruction starts.
      OP_MISC_MEM: begin
        dec_o.fence_i = (funct3 == 3'b001);
        dec_o.illegal = (funct3[2:1] != 2'b00);
      end

      OP_SYSTEM: begin
        if (funct3[1:0] != 2'b00) begin
          dec_o.csr_op      = csr_op_e'(funct3[1:0]);
          dec_o.csr_use_imm = funct3[2];
          dec_o.rd_we       = 1'b1;
          dec_o.wb_sel      = WB_CSR;
        end else begin
          dec_o.ecall   = (instr_i == INSTR_ECALL);
          dec_o.ebreak  = (instr_i == INSTR_EBREAK);
          dec_o.mret    = (instr_i == INSTR_MRET);
          dec_o.wfi     = (instr_i == INSTR_WFI);
          dec_o.illegal = !(dec_o.ecall || dec_o.ebreak || dec_o.mret || dec_o.wfi);
        end
      end

      default: dec_o.illegal = 1'b1;
    endcase

    // An illegal instruction must not change any state. The other fields only select
    // operands. They keep their value, so that the datapath does not wait for this check.
    if (dec_o.illegal) begin
      dec_o.rd_we   = 1'b0;
      dec_o.branch  = 1'b0;
      dec_o.jal     = 1'b0;
      dec_o.jalr    = 1'b0;
      dec_o.load    = 1'b0;
      dec_o.store   = 1'b0;
      dec_o.fence_i = 1'b0;
    end
  end

endmodule
