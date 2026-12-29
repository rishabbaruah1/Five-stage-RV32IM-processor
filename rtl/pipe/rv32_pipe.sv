// IF issues a synchronous read. ID predicts conditional branches. EX
// resolves them. MEM owns all side effects, WB writes the register file.
module rv32_pipe #(
    parameter bit ICACHE = 1, DCACHE = 1, PREDICT = 1,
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

  logic [31:0] fetch_pc, id_pc, ex_pc, mem_pc, id_instr, ex_instr, instr;
  logic id_valid, ex_valid, mem_valid, id_err, ex_err, mem_err;
  logic hold_mem, hold_ex, flush, recover, issue;
  logic [31:0] restart, correction;
  decoded_t id_dec, x, dec;
  decoder u_decode (.instr_i(id_instr), .dec_o(id_dec));

  // A hit supplies the same one-cycle response as the synchronous RAM and
  // suppresses the backing instruction read. A fence kills all in-flight fills.
  logic i_hit, id_hit;
  logic [31:0] i_word, id_word;
  word_cache u_ic (
      .clk_i(clk_i), .clear_i(rst_i || (flush && dec.fence_i)),
      .lookup_i(imem_addr_o), .hit_o(i_hit), .data_o(i_word),
      .update_i(ICACHE && id_valid && !id_hit && !imem_err_i && issue),
      .invalidate_i(1'b0), .address_i(id_pc), .data_i(imem_rdata_i)
  );
  assign id_instr = id_hit ? id_word : imem_rdata_i;
  assign id_err = !id_hit && imem_err_i;

  logic [1:0] bht[64];
  logic predict_id, predicted, taken;
  assign predict_id = PREDICT && id_valid && id_dec.branch && bht[id_pc[7:2]][1];
  assign issue = !rst_i && !hold_mem && !hold_ex;
  assign imem_addr_o = flush ? restart : recover ? correction :
                       predict_id ? id_pc + id_dec.imm : fetch_pc;
  assign imem_en_o = issue && !(ICACHE && i_hit && !flush);

  logic [31:0] read_a, read_b, saved_a, saved_b, a, b, wb_data, rd_data;
  logic [4:0] wb_rd;
  logic [31:0] mem_result;
  logic wb_we, rd_we, retire;
  logic late_dependency;
`ifdef RELAX_BYPASS
  // FPGA experiment. Let a dependent EX wait for the registered WB value.
  // The field comparisons conservatively include immediate bits.
  assign late_dependency = mem_valid && ex_valid && (dec.load || dec.csr_op != CSR_NONE)
      && instr[11:7] != 0 && (ex_instr[19:15] == instr[11:7] ||
                             ex_instr[24:20] == instr[11:7]);
`else
  assign late_dependency = 0;
`endif
  regfile u_regfile (
      .clk_i(clk_i), .rs1_addr_i(id_instr[19:15]), .rs2_addr_i(id_instr[24:20]),
      .rs1_data_o(read_a), .rs2_data_o(read_b), .we_i(wb_we && !rst_i),
      .rd_addr_i(wb_rd), .rd_data_i(wb_data)
  );
  function automatic logic [31:0] bypass_wb(input logic [4:0] rs, input logic [31:0] raw);
    return wb_we && rs != 0 && rs == wb_rd ? wb_data : raw;
  endfunction
  function automatic logic [31:0] forward(input logic [4:0] rs, input logic [31:0] raw);
`ifdef RELAX_BYPASS
    if (mem_valid && dec.rd_we && rs != 0 && rs == instr[11:7]) return mem_result;
`else
    if (rd_we && rs != 0 && rs == instr[11:7]) return rd_data;
`endif
    return bypass_wb(rs, raw);
  endfunction
  assign a = forward(ex_instr[19:15], saved_a);
  assign b = forward(ex_instr[24:20], saved_b);

  logic [31:0] alu_result, address, target;
  logic eq, lt, ltu, cmp;
  alu u_alu (
      .op_i(x.alu_op),
      .a_i(x.alu_a_sel == ALU_A_PC ? ex_pc : x.alu_a_sel == ALU_A_ZERO ? 0 : a),
      .b_i(x.alu_b_imm ? x.imm : b), .result_o(alu_result),
      .eq_o(eq), .lt_o(lt), .ltu_o(ltu)
  );
  assign address = (x.addr_rs1 ? a : ex_pc) + x.imm;
  assign target = {address[31:1], address[0] && !x.jalr};
  assign cmp = ex_instr[14:13] == 2 ? lt : ex_instr[14:13] == 3 ? ltu : eq;
  assign taken = x.jal || x.jalr || (x.branch && (cmp != ex_instr[12]));
  assign recover = ex_valid && (taken != predicted);
  assign correction = taken ? target : ex_pc + 4;

  logic is_m, m_done;
  logic [31:0] m_result;
  assign is_m = ex_valid && ex_instr[6:0] == OP_REG && ex_instr[31:25] == 1;
  assign hold_ex = ((is_m && !m_done) || late_dependency) && !flush;
  muldiv u_m (
      .clk_i(clk_i), .rst_i(rst_i || flush), .start_i(is_m && !hold_mem && !late_dependency),
      .consume_i(issue), .op_i(ex_instr[14:12]), .a_i(a), .b_i(b),
      .done_o(m_done), .result_o(m_result)
  );

  logic [31:0] mem_addr, mem_a, mem_b, load_data, csr_data;
  logic mem_taken, bad_target, active, req, busy, done, misaligned, d_hit, cached, ram;
  logic [31:0] d_word;
  logic bus_error, csr_irq, wake, take_irq, illegal, trap, exception;
  logic [4:0] irq_cause, cause;
  logic [31:0] mtvec, mepc, value;
  assign take_irq = mem_valid && csr_irq && !busy && !(dec.wfi && !mem_err);
  assign active = mem_valid && !mem_err && !take_irq && !rst_i;
  assign ram = mem_addr[31:16] == 16'h8000;
  assign cached = DCACHE && ram && dec.load && d_hit;
  assign dmem_req_o = req && !cached;
  word_cache u_dc (
      .clk_i(clk_i), .clear_i(rst_i), .lookup_i(mem_addr),
      .hit_o(d_hit), .data_o(d_word),
      .update_i(DCACHE && dmem_req_o && ram && dmem_ready_i && !dmem_err_i),
      .invalidate_i(dec.store), .address_i(mem_addr), .data_i(dmem_rdata_i)
  );
  lsu u_lsu (
      .clk_i(clk_i), .rst_i(rst_i), .load_i(active && dec.load),
      .store_i(active && dec.store), .size_i(dec.mem_size), .unsigned_i(dec.mem_unsigned),
      .addr_i(mem_addr), .wdata_i(mem_b), .misaligned_o(misaligned), .busy_o(busy),
      .done_o(done), .err_o(bus_error), .rdata_o(load_data),
      .req_o(req), .we_o(dmem_we_o), .be_o(dmem_be_o), .addr_o(dmem_addr_o),
      .wdata_o(dmem_wdata_o), .ready_i(cached || dmem_ready_i),
      .err_i(dmem_err_i), .rdata_i(cached ? d_word : dmem_rdata_i)
  );
  assign hold_mem = (req && !done) || (active && dec.wfi && !wake);

  always_comb begin
    exception = mem_valid && !take_irq;
    cause = EXC_ILLEGAL;
    value = 0;
    if (mem_err) begin
      cause = EXC_INSTR_FAULT;
      value = mem_pc;
    end else if (dec.illegal || illegal) value = instr;
    else if (dec.ebreak) cause = EXC_BREAKPOINT;
    else if (dec.ecall) cause = EXC_ECALL_M;
    else if (bad_target) begin
      cause = EXC_INSTR_MISALIGNED;
      value = mem_addr;
    end else if (misaligned) begin
      cause = dec.store ? EXC_STORE_MISALIGNED : EXC_LOAD_MISALIGNED;
      value = mem_addr;
    end else if (done && !cached && bus_error) begin
      cause = dec.store ? EXC_STORE_FAULT : EXC_LOAD_FAULT;
      value = mem_addr;
    end else exception = 0;
  end
  assign trap = take_irq || exception;
  assign retire = active && !exception && !hold_mem;
  assign flush = trap || (retire && (dec.mret || dec.fence_i));
  assign restart = trap ? mtvec : dec.mret ? mepc : mem_pc + 4;
  csr #(.HAS_M(1)) u_csr (
      .clk_i(clk_i), .rst_i(rst_i), .op_i(dec.csr_op), .addr_i(instr[31:20]),
      .write_i(dec.csr_op == CSR_WRITE || instr[19:15] != 0),
      .operand_i(dec.csr_use_imm ? {27'b0, instr[19:15]} : mem_a),
      .commit_i(retire), .rdata_o(csr_data), .illegal_o(illegal),
      .trap_i(trap), .trap_is_irq_i(take_irq), .trap_cause_i(take_irq ? irq_cause : cause),
      .trap_pc_i(mem_pc), .trap_value_i(take_irq ? 0 : value),
      .mret_i(retire && dec.mret), .mtvec_o(mtvec), .mepc_o(mepc),
      .irq_external_i(irq_external_i), .irq_software_i(irq_software_i),
      .irq_timer_i(irq_timer_i), .irq_o(csr_irq), .irq_cause_o(irq_cause),
      .irq_wake_o(wake), .retire_i(retire)
  );
  assign rd_we = retire && dec.rd_we;
  assign rd_data = dec.load ? load_data : dec.csr_op != CSR_NONE ? csr_data : mem_result;

  // Older instructions drain during a long EX operation. Keep forwarded
  // operands across stalls even after their producer has left WB.
  logic mem_prediction;  // exported through the simulation hierarchy
  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      fetch_pc <= RESET_PC;
      id_valid <= 0;
      ex_valid <= 0;
      mem_valid <= 0;
      wb_we <= 0;
      id_hit <= 0;
      for (int i = 0; i < 64; i++) bht[i] <= 2'b01;
    end else begin
      wb_we <= rd_we;
      wb_data <= rd_data;
      wb_rd <= instr[11:7];
      if (retire && dec.branch && PREDICT) begin
        if (mem_taken && bht[mem_pc[7:2]] != 3)
          bht[mem_pc[7:2]] <= bht[mem_pc[7:2]] + 1'b1;
        if (!mem_taken && bht[mem_pc[7:2]] != 0)
          bht[mem_pc[7:2]] <= bht[mem_pc[7:2]] - 1'b1;
      end
      if (!hold_mem) begin
        mem_valid <= ex_valid && !flush && !hold_ex;
        mem_pc <= ex_pc;
        mem_err <= ex_err;
        instr <= ex_instr;
        dec <= x;
        if (is_m) begin
          dec.illegal <= 0;
          dec.rd_we <= 1;
        end
        mem_addr <= x.jalr ? target : address;
        mem_a <= a;
        mem_b <= b;
        mem_taken <= taken;
        mem_prediction <= predicted;
        bad_target <= taken && target[1];
        mem_result <= is_m ? m_result : x.wb_sel == WB_PC4 ? ex_pc + 4 : alu_result;
      end
      if (issue) begin
        ex_valid <= id_valid && !recover && !flush;
        ex_pc <= id_pc;
        ex_instr <= id_instr;
        ex_err <= id_err;
        x <= id_dec;
        saved_a <= bypass_wb(id_instr[19:15], read_a);
        saved_b <= bypass_wb(id_instr[24:20], read_b);
        predicted <= predict_id;
        fetch_pc <= imem_addr_o + 4;
        id_valid <= 1;
        id_pc <= imem_addr_o;
        id_hit <= ICACHE && i_hit && !flush;
        id_word <= i_word;
      end else begin
        saved_a <= a;
        saved_b <= b;
      end
    end
  end
endmodule
