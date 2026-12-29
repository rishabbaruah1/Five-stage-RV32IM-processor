// Runs one RISC-V program on the core with a simple memory (suites I-ISA, I-TRAP).
//
// The program checks itself and reports through these registers:
//   0xF000_0000  end the test: 1 = pass, (n * 2) + 1 = check n failed
//   0xF000_0004  count one successful comparison
//   0xF000_0008  drive the interrupt lines, using the bit positions of mip
//   0xF000_000C  set lines after a delay: bits 31:16 = cycles, 15:0 = lines
//   0xF000_0010  read: returns a value that increases by one with every read
//   0xF000_0014  read: longest interrupt latency seen so far (AC-13)
//   0xF000_0018  write one character to the log
//
// Any other address outside the RAM answers with an error.
//
// +waits=N adds up to N random wait cycles to every data access.
module core_tb;
  import tb_pkg::*;

  localparam time CLK_PERIOD = 20ns;
  localparam logic [31:0] RAM_BASE = 32'h8000_0000;
  localparam int unsigned RAM_WORDS = 1 << 19;  // 2 MiB; official tests need more than the SoC has
  localparam logic [31:0] REG_EXIT = 32'hF000_0000;
  localparam logic [31:0] REG_CHECK = 32'hF000_0004;
  localparam logic [31:0] REG_IRQ = 32'hF000_0008;
  localparam logic [31:0] REG_IRQ_DELAY = 32'hF000_000C;
  localparam logic [31:0] REG_COUNTER = 32'hF000_0010;
  localparam logic [31:0] REG_LATENCY = 32'hF000_0014;
  localparam logic [31:0] REG_CONSOLE = 32'hF000_0018;

  logic        clk, rst;
  logic        imem_en, imem_err, dmem_req, dmem_we, dmem_ready, dmem_err;
  logic [31:0] imem_addr, imem_rdata, dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0]  dmem_be;
  logic [31:0] ram[RAM_WORDS];
  logic [15:0] irq_lines;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

`ifdef PIPE5
  rv32_pipe #(.ICACHE(`IC), .DCACHE(`DC), .PREDICT(`BP), .RESET_PC(RAM_BASE)) dut (
`else
  rv32_core #(.RESET_PC(RAM_BASE)) dut (
`endif
      .clk_i(clk), .rst_i(rst), .imem_en_o(imem_en), .imem_addr_o(imem_addr),
      .imem_rdata_i(imem_rdata), .imem_err_i(imem_err), .dmem_req_o(dmem_req),
      .dmem_we_o(dmem_we), .dmem_be_o(dmem_be),
      .dmem_addr_o(dmem_addr), .dmem_wdata_o(dmem_wdata), .dmem_ready_i(dmem_ready),
      .dmem_err_i(dmem_err), .dmem_rdata_i(dmem_rdata), .irq_external_i(irq_lines[11]),
      .irq_software_i(irq_lines[3]), .irq_timer_i(irq_lines[7])
  );

  function automatic logic in_ram(input logic [31:0] addr);
    return (addr - RAM_BASE) < (RAM_WORDS * 4);
  endfunction

  function automatic int unsigned index(input logic [31:0] addr);
    return (addr - RAM_BASE) >> 2;
  endfunction

  always_ff @(posedge clk) begin
    if (imem_en) begin
      imem_rdata <= in_ram(imem_addr) ? ram[index(imem_addr)] : $urandom;
      imem_err   <= !in_ram(imem_addr);
    end
  end

  // Interrupt latency as defined for AC-13: from the first edge where the
  // pending, enable and global enable bits are all 1 to the first edge where the
  // handler's first instruction is in the execute stage. Only interrupts that
  // arrive with the bus idle and outside WFI count.
  int unsigned latency, max_latency;
  logic        measuring;
  always_ff @(posedge clk) begin
    if (rst) begin
      measuring   <= 1'b0;
      max_latency <= 0;
    end else if (!measuring) begin
      if (dut.csr_irq && !dmem_req && !dut.dec.wfi) begin
        measuring <= 1'b1;
        latency   <= 1;
      end
    end else begin
      latency <= latency + 1;
      if (dut.ex_valid && dut.ex_pc == dut.mtvec) begin
        measuring <= 1'b0;
        if (latency > max_latency) max_latency <= latency;
      end
    end
  end

  int unsigned max_waits, waits_left, read_count, irq_delay;
  logic [15:0] irq_delayed_lines;
  always_ff @(posedge clk) begin
    dmem_ready <= 1'b0;
    if (irq_delay != 0) begin
      irq_delay <= irq_delay - 1;
      if (irq_delay == 1) irq_lines <= irq_lines | irq_delayed_lines;
    end
    if (rst) begin
      recording <= 0;
      waits_left <= 0;
      read_count <= 0;
      irq_delay  <= 0;
      irq_lines  <= '0;
    end else if (dmem_req && !dmem_ready) begin
      if (waits_left != 0) begin
        waits_left <= waits_left - 1;
      end else begin
        dmem_ready <= 1'b1;
        dmem_err   <= 1'b0;
        dmem_rdata <= $urandom;  // only reads of valid addresses may be used
        waits_left <= $urandom_range(max_waits);
        if (in_ram(dmem_addr)) begin
          dmem_rdata <= ram[index(dmem_addr)];
          for (int i = 0; i < 4; i++) begin
            if (dmem_we && dmem_be[i]) ram[index(dmem_addr)][8*i+:8] <= dmem_wdata[8*i+:8];
          end
        end else if (dmem_we && dmem_addr == 32'hF000_001C) begin
          recording <= dmem_wdata[0];
          if (recording && !dmem_wdata[0])
            $display("PERF %0d %0d %0d %0d %0d %0d %0d %0d", cycles, retired,
                     fetches, i_hits, reads, d_hits, branches, correct);
        end else if (dmem_we && dmem_addr == REG_CHECK) begin
          count_check();
        end else if (dmem_we && dmem_addr == REG_EXIT) begin
          if (dmem_wdata != 32'd1) begin
            report_error($sformatf("program check %0d failed", dmem_wdata >> 1));
          end
          if (max_latency != 0) $display("Longest interrupt latency: %0d cycles", max_latency);
          finish_test(32'($time / CLK_PERIOD));
        end else if (dmem_we && dmem_addr == REG_IRQ) begin
          irq_lines <= dmem_wdata[15:0];
        end else if (dmem_we && dmem_addr == REG_IRQ_DELAY) begin
          irq_delay         <= 32'(dmem_wdata[31:16]);
          irq_delayed_lines <= dmem_wdata[15:0];
        end else if (dmem_we && dmem_addr == REG_CONSOLE) begin
          $write("%c", dmem_wdata[7:0]);
        end else if (!dmem_we && dmem_addr == REG_COUNTER) begin
          dmem_rdata <= read_count;
          read_count <= read_count + 1;
        end else if (!dmem_we && dmem_addr == REG_LATENCY) begin
          dmem_rdata <= max_latency;
        end else begin
          dmem_err <= 1'b1;
        end
      end
    end
  end

  // Bracket measurements with writes to a testbench-only register.
  logic recording;
  longint unsigned cycles, retired, fetches, i_hits, reads, d_hits, branches, correct;
  always_ff @(posedge clk) begin
    if (rst || !recording) begin
      cycles <= 0;
      retired <= 0;
      fetches <= 0;
      i_hits <= 0;
      reads <= 0;
      d_hits <= 0;
      branches <= 0;
      correct <= 0;
    end else begin
      cycles <= cycles + 1;
      if (dut.retire) retired <= retired + 1;
`ifdef PIPE5
      if (dut.issue) begin
        fetches <= fetches + 1;
        if (!imem_en) i_hits <= i_hits + 1;
      end
      if (dut.retire && dut.dec.load && dut.ram) begin
        reads <= reads + 1;
        if (dut.cached) d_hits <= d_hits + 1;
      end
      if (dut.retire && dut.dec.branch) begin
        branches <= branches + 1;
        if (dut.mem_prediction == dut.mem_taken) correct <= correct + 1;
      end
`endif
    end
  end

  // One architectural event per retiring instruction, before the WB edge.
  always @(posedge clk) begin
    if (!rst && dut.retire && $test$plusargs("trace"))
      $display("RET %08x %08x %0d %08x %08x %x %08x",
`ifdef PIPE5
               dut.mem_pc,
`else
               dut.ex_pc,
`endif
               dut.instr, dut.rd_we ? dut.instr[11:7] : 5'd0,
               dut.rd_we && dut.instr[11:7] != 0 ? dut.rd_data : 32'd0,
               dut.u_lsu.addr_i, dmem_be, dmem_wdata);
  end
  assert property (@(posedge clk) disable iff (rst)
      dmem_req && !dmem_ready |=> dmem_req &&
      $stable({dmem_addr, dmem_we, dmem_be, dmem_wdata}));
  assert property (@(posedge clk) disable iff (rst) dut.trap |-> !dut.rd_we);

`ifdef PIPE5
  assert property (@(posedge clk) disable iff (rst)
      dut.hold_mem |=> $stable({dut.mem_pc, dut.instr, dut.ex_pc, dut.ex_instr}));
  assert property (@(posedge clk) disable iff (rst)
      dut.flush |=> !dut.mem_valid && !dut.ex_valid);
  assert property (@(posedge clk) disable iff (rst)
      dut.cached && dut.active |-> !dmem_req && dut.ram);
  assert property (@(posedge clk) disable iff (rst)
      dut.retire && dut.dec.fence_i |=> dut.u_ic.valid == 0 && !dut.id_hit)
      else report_error("FENCE.I preserved stale instructions");
  assert property (@(posedge clk) disable iff (rst)
      dut.hold_ex && !dut.hold_mem |=> !dut.mem_valid);
`endif

  string image;
  initial begin
    start_wave();
    if (!$value$plusargs("image=%s", image)) $fatal(1, "missing +image=<hex file>");
    if (!$value$plusargs("waits=%d", max_waits)) max_waits = 0;
    require_file(image);
    $readmemh(image, ram);
    rst = 1'b1;
    repeat (3) @(negedge clk);
    rst = 1'b0;
  end

endmodule
