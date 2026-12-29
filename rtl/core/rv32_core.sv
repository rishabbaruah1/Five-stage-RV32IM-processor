// RV32I processor core: two stages, in order, one instruction per cycle.
//
//   Fetch    fetch_pc is presented to a synchronous memory.
//   Execute  the instruction arrives and is decoded, executed and written back.
//
// Each instruction reads and writes registers in the same stage, so there are
// no register data hazards and no forwarding. What remains:
//   Stall  a load or store holds both stages until the bus answers.
//   Flush  a taken branch, jump or trap discards the one instruction being fetched.
//
// Traps are precise. An instruction that traps changes no register or memory,
// and because instructions execute one at a time, all earlier ones are complete.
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
    input  logic        imem_err_i,    // timed like imem_rdata_i
    // Data bus, described in lsu.sv
    output logic        dmem_req_o,
    output logic        dmem_we_o,
    output logic [3:0]  dmem_be_o,
    output logic [31:0] dmem_addr_o,
    output logic [31:0] dmem_wdata_o,
    input  logic        dmem_ready_i,
    input  logic        dmem_err_i,
    input  logic [31:0] dmem_rdata_i,
    // Interrupt requests, level sensitive
    input  logic        irq_external_i,
    input  logic        irq_software_i,
    input  logic        irq_timer_i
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

  // An interrupt replaces the instruction in the execute stage before it has any
  // effect. It must wait if that instruction already has a bus access in progress.
  // WFI finishes first, so that MRET returns to the instruction after it.
  logic       csr_irq, irq_wake, take_irq, wfi;
  logic [4:0] irq_cause;
  logic       lsu_busy;
  assign wfi      = dec.wfi && !imem_err_i;
  assign take_irq = ex_valid && csr_irq && !lsu_busy && !wfi;

  // High when the instruction may take effect, unless it raises an exception
  logic active;
  assign active = ex_valid && !imem_err_i && !take_irq;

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

  // Addresses have their own adder. Branches keep the ALU busy comparing, and for a
  // load or store the ALU's result multiplexer would lengthen the path to memory.
  // JALR clears bit 0 of its target, as the ISA requires.
  logic [31:0] address, target;
  assign address = (dec.addr_rs1 ? rs1_data : ex_pc) + dec.imm;
  assign target  = {address[31:1], address[0] && !dec.jalr};

  // ---- Memory access ---------------------------------------------------------

  logic        lsu_done, lsu_misaligned, lsu_err;
  logic [31:0] load_data;

  lsu u_lsu (
      .clk_i(clk_i),
      .rst_i(rst_i),
      .load_i(active && dec.load),
      .store_i(active && dec.store),
      .size_i(dec.mem_size),
      .unsigned_i(dec.mem_unsigned),
      .addr_i(address),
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
      .err_i(dmem_err_i),
      .rdata_i(dmem_rdata_i)
  );

  assign stall = (dmem_req_o && !lsu_done) || (active && wfi && !irq_wake);

  // ---- Exceptions, in the priority order of the privileged specification -----

  logic        exception;
  logic [4:0]  exception_cause;
  logic [31:0] exception_value;
  logic        csr_illegal;

  always_comb begin
    exception       = ex_valid && !take_irq;
    exception_cause = EXC_ILLEGAL;
    exception_value = '0;
    if (imem_err_i) begin
      exception_cause = EXC_INSTR_FAULT;
      exception_value = ex_pc;
    end else if (dec.illegal || csr_illegal) begin
      exception_cause = EXC_ILLEGAL;
      exception_value = instr;
    end else if (dec.ebreak) begin
      exception_cause = EXC_BREAKPOINT;
    end else if (dec.ecall) begin
      exception_cause = EXC_ECALL_M;
    end else if (taken && target[1]) begin
      exception_cause = EXC_INSTR_MISALIGNED;
      exception_value = target;
    end else if (lsu_misaligned) begin
      exception_cause = dec.store ? EXC_STORE_MISALIGNED : EXC_LOAD_MISALIGNED;
      exception_value = address;
    end else if (lsu_done && lsu_err) begin
      exception_cause = dec.store ? EXC_STORE_FAULT : EXC_LOAD_FAULT;
      exception_value = address;
    end else begin
      exception = 1'b0;
    end
  end

  logic retire;
  assign retire = active && !exception && !stall;

  // ---- Control and status registers ------------------------------------------

  logic        trap, mret;
  logic [31:0] csr_rdata, mtvec, mepc;
  assign trap = take_irq || exception;
  assign mret = active && dec.mret;

  csr u_csr (
      .clk_i(clk_i),
      .rst_i(rst_i),
      .op_i(dec.csr_op),
      .addr_i(instr[31:20]),
      // Set and clear with x0 or a zero immediate only read.
      .write_i((dec.csr_op == CSR_WRITE) || (instr[19:15] != 5'd0)),
      .operand_i(dec.csr_use_imm ? {27'b0, instr[19:15]} : rs1_data),
      // The only exception of a CSR instruction is an illegal one, which csr.sv handles.
      .commit_i(active),
      .rdata_o(csr_rdata),
      .illegal_o(csr_illegal),
      .trap_i(trap),
      .trap_is_irq_i(take_irq),
      .trap_cause_i(take_irq ? irq_cause : exception_cause),
      .trap_pc_i(ex_pc),
      .trap_value_i(take_irq ? '0 : exception_value),
      .mret_i(mret),
      .mtvec_o(mtvec),
      .mepc_o(mepc),
      .irq_external_i(irq_external_i),
      .irq_software_i(irq_software_i),
      .irq_timer_i(irq_timer_i),
      .irq_o(csr_irq),
      .irq_cause_o(irq_cause),
      .irq_wake_o(irq_wake),
      .retire_i(retire)
  );

  // ---- Redirect --------------------------------------------------------------

  // FENCE.I refetches the next instruction, which may have been overwritten
  // after it was fetched.
  assign redirect = trap || (active && (taken || dec.mret || dec.fence_i));

  always_comb begin
    if (trap)             redirect_pc = mtvec;
    else if (dec.mret)    redirect_pc = mepc;
    else if (dec.fence_i) redirect_pc = ex_pc + 32'd4;
    else                  redirect_pc = target;
  end

  // ---- Write back ------------------------------------------------------------

  always_comb begin
    case (dec.wb_sel)
      WB_MEM:  rd_data = load_data;
      WB_PC4:  rd_data = ex_pc + 32'd4;
      WB_CSR:  rd_data = csr_rdata;
      default: rd_data = alu_result;
    endcase
  end
  assign rd_we = retire && dec.rd_we;

endmodule
