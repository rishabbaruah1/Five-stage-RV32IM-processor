// RV32I processor core: two stages, in order, one instruction per cycle.
//
//   Fetch    fetch_pc is presented to a synchronous memory.
//   Execute  the instruction arrives and is decoded, executed and written back.
//
// Each instruction reads and writes registers in the same stage, so there are
// no register data hazards and no forwarding. What remains:
//   Stall  a load or store holds both stages until the bus answers.
//   Flush  a taken branch or jump discards the one instruction being fetched.
//
// The redirect target is registered in fetch_pc instead of driving the memory
// address directly. That costs one cycle per taken branch and keeps the memory
// address out of the decode, compare and branch path.
module rv32_core #(
    parameter logic [31:0] RESET_PC = 32'h0000_1000
) (
    input  logic        clk_i,
    input  logic        rst_i,
    // Instruction memory: data is valid one cycle after imem_en_o and is held
    // while imem_en_o is low.
    output logic        imem_en_o,
    output logic [31:0] imem_addr_o,
    input  logic [31:0] imem_rdata_i,
    // Data bus, described in lsu.sv
    output logic        dmem_req_o,
    output logic        dmem_we_o,
    output logic [3:0]  dmem_be_o,
    output logic [31:0] dmem_addr_o,
    output logic [31:0] dmem_wdata_o,
    input  logic        dmem_ready_i,
    input  logic [31:0] dmem_rdata_i
);
  import rv32_pkg::*;

  // ---- Fetch -----------------------------------------------------------------

  logic [31:0] fetch_pc, ex_pc;
  logic        ex_valid;  // low for the cycle after a flush
  logic        stall, redirect;
  logic [31:0] redirect_pc;

  assign imem_en_o   = !stall;
  assign imem_addr_o = fetch_pc;

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      fetch_pc <= RESET_PC;
      ex_valid <= 1'b0;
      ex_pc    <= RESET_PC;
    end else if (!stall) begin
      fetch_pc <= redirect ? redirect_pc : fetch_pc + 32'd4;
      ex_valid <= !redirect;
      ex_pc    <= fetch_pc;
    end
  end

  // ---- Decode and register read ----------------------------------------------

  logic [31:0] instr;
  decoded_t    dec;
  assign instr = imem_rdata_i;

  decoder u_decoder (.instr_i(instr), .dec_o(dec));

  logic [31:0] rs1_data, rs2_data, rd_data;
  logic        rd_we;

  regfile u_regfile (
      .clk_i(clk_i),
      .rs1_addr_i(instr[19:15]),
      .rs1_data_o(rs1_data),
      .rs2_addr_i(instr[24:20]),
      .rs2_data_o(rs2_data),
      .we_i(rd_we),
      .rd_addr_i(instr[11:7]),
      .rd_data_i(rd_data)
  );

  // ---- Execute ---------------------------------------------------------------

  logic [31:0] alu_a, alu_b, alu_result;
  logic        eq, lt, ltu;

  always_comb begin
    case (dec.alu_a_sel)
      ALU_A_PC:   alu_a = ex_pc;
      ALU_A_ZERO: alu_a = '0;
      default:    alu_a = rs1_data;
    endcase
  end
  assign alu_b = dec.alu_b_imm ? dec.imm : rs2_data;

  alu u_alu (
      .op_i(dec.alu_op),
      .a_i(alu_a),
      .b_i(alu_b),
      .result_o(alu_result),
      .eq_o(eq),
      .lt_o(lt),
      .ltu_o(ltu)
  );

  // funct3[2:1] picks the comparison and funct3[0] inverts it.
  logic condition, taken;
  always_comb begin
    case (instr[14:13])
      2'b10:   condition = lt;
      2'b11:   condition = ltu;
      default: condition = eq;
    endcase
  end
  assign taken = dec.jal || dec.jalr || (dec.branch && (condition != instr[12]));

  // Branches keep the ALU busy comparing, so targets use a separate adder.
  // JALR clears bit 0 of its target, as the ISA requires.
  logic [31:0] target;
  assign target = dec.jalr ? {alu_result[31:1], 1'b0} : ex_pc + dec.imm;

  assign redirect    = ex_valid && taken;
  assign redirect_pc = target;

  // ---- Memory access ---------------------------------------------------------

  logic        lsu_done, lsu_misaligned, lsu_busy, lsu_err;
  logic [31:0] load_data;

  lsu u_lsu (
      .clk_i(clk_i),
      .rst_i(rst_i),
      .load_i(ex_valid && dec.load),
      .store_i(ex_valid && dec.store),
      .size_i(dec.mem_size),
      .unsigned_i(dec.mem_unsigned),
      .addr_i(alu_result),
      .wdata_i(rs2_data),
      .misaligned_o(lsu_misaligned),
      .busy_o(lsu_busy),
      .done_o(lsu_done),
      .err_o(lsu_err),
      .rdata_o(load_data),
      .req_o(dmem_req_o),
      .we_o(dmem_we_o),
      .be_o(dmem_be_o),
      .addr_o(dmem_addr_o),
      .wdata_o(dmem_wdata_o),
      .ready_i(dmem_ready_i),
      .err_i(1'b0),
      .rdata_i(dmem_rdata_i)
  );

  assign stall = dmem_req_o && !lsu_done;

  // Traps are not implemented yet, so these are collected but unused.
  logic unused_trap_inputs;
  assign unused_trap_inputs = &{1'b0, lsu_misaligned, lsu_busy, lsu_err, dec};

  // ---- Write back ------------------------------------------------------------

  always_comb begin
    case (dec.wb_sel)
      WB_MEM:  rd_data = load_data;
      WB_PC4:  rd_data = ex_pc + 32'd4;
      default: rd_data = alu_result;
    endcase
  end
  assign rd_we = ex_valid && dec.rd_we && !stall;

endmodule
