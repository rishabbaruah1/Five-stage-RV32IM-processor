// Unconstrained operands. Match all RV32I register operations against the
// generated riscv-formal models, including suppression of writes to x0.
module alu_miter (
    input logic [31:0] instr, a, b,
    output logic ok
);
  import rv32_pkg::*;
  decoded_t dec;
  logic [31:0] result;
  logic eq, lt, ltu;
  decoder u_decode (.instr_i(instr), .dec_o(dec));
  alu u_alu (.op_i(dec.alu_op), .a_i(a), .b_i(b), .result_o(result),
             .eq_o(eq), .lt_o(lt), .ltu_o(ltu));
  logic [9:0] valid;
  logic [31:0] data[10];
  rvfi_insn_add u_add (
      .rvfi_valid(1'b1), .rvfi_insn(instr), .rvfi_pc_rdata(32'd0),
      .rvfi_rs1_rdata(a), .rvfi_rs2_rdata(b), .rvfi_mem_rdata(32'd0),
      .spec_valid(valid[0]), .spec_rd_wdata(data[0])
  );
  rvfi_insn_sub u_sub (
      .rvfi_valid(1'b1), .rvfi_insn(instr), .rvfi_pc_rdata(32'd0),
      .rvfi_rs1_rdata(a), .rvfi_rs2_rdata(b), .rvfi_mem_rdata(32'd0),
      .spec_valid(valid[1]), .spec_rd_wdata(data[1])
  );
  rvfi_insn_sll u_sll (
      .rvfi_valid(1'b1), .rvfi_insn(instr), .rvfi_pc_rdata(32'd0),
      .rvfi_rs1_rdata(a), .rvfi_rs2_rdata(b), .rvfi_mem_rdata(32'd0),
      .spec_valid(valid[2]), .spec_rd_wdata(data[2])
  );
  rvfi_insn_slt u_slt (
      .rvfi_valid(1'b1), .rvfi_insn(instr), .rvfi_pc_rdata(32'd0),
      .rvfi_rs1_rdata(a), .rvfi_rs2_rdata(b), .rvfi_mem_rdata(32'd0),
      .spec_valid(valid[3]), .spec_rd_wdata(data[3])
  );
  rvfi_insn_sltu u_sltu (
      .rvfi_valid(1'b1), .rvfi_insn(instr), .rvfi_pc_rdata(32'd0),
      .rvfi_rs1_rdata(a), .rvfi_rs2_rdata(b), .rvfi_mem_rdata(32'd0),
      .spec_valid(valid[4]), .spec_rd_wdata(data[4])
  );
  rvfi_insn_xor u_xor (
      .rvfi_valid(1'b1), .rvfi_insn(instr), .rvfi_pc_rdata(32'd0),
      .rvfi_rs1_rdata(a), .rvfi_rs2_rdata(b), .rvfi_mem_rdata(32'd0),
      .spec_valid(valid[5]), .spec_rd_wdata(data[5])
  );
  rvfi_insn_srl u_srl (
      .rvfi_valid(1'b1), .rvfi_insn(instr), .rvfi_pc_rdata(32'd0),
      .rvfi_rs1_rdata(a), .rvfi_rs2_rdata(b), .rvfi_mem_rdata(32'd0),
      .spec_valid(valid[6]), .spec_rd_wdata(data[6])
  );
  rvfi_insn_sra u_sra (
      .rvfi_valid(1'b1), .rvfi_insn(instr), .rvfi_pc_rdata(32'd0),
      .rvfi_rs1_rdata(a), .rvfi_rs2_rdata(b), .rvfi_mem_rdata(32'd0),
      .spec_valid(valid[7]), .spec_rd_wdata(data[7])
  );
  rvfi_insn_or u_or (
      .rvfi_valid(1'b1), .rvfi_insn(instr), .rvfi_pc_rdata(32'd0),
      .rvfi_rs1_rdata(a), .rvfi_rs2_rdata(b), .rvfi_mem_rdata(32'd0),
      .spec_valid(valid[8]), .spec_rd_wdata(data[8])
  );
  rvfi_insn_and u_and (
      .rvfi_valid(1'b1), .rvfi_insn(instr), .rvfi_pc_rdata(32'd0),
      .rvfi_rs1_rdata(a), .rvfi_rs2_rdata(b), .rvfi_mem_rdata(32'd0),
      .spec_valid(valid[9]), .spec_rd_wdata(data[9])
  );
  always_comb begin
    ok = (eq == (a == b)) && (lt == ($signed(a) < $signed(b))) && (ltu == (a < b));
    if (instr[6:0] == OP_REG) ok &= (dec.illegal == !(|valid));
    for (int i = 0; i < 10; i++) begin
      if (valid[i]) begin
        ok &= dec.rd_we && !dec.alu_b_imm && dec.alu_a_sel == ALU_A_RS1;
        ok &= ((instr[11:7] == 0 ? 32'd0 : result) == data[i]);
      end
    end
  end
endmodule
