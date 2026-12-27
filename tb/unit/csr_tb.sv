// Unit tests for the control and status registers (suite U-CSR).
module csr_tb;
  import tb_pkg::*;
  import rv32_pkg::*;

  localparam time CLK_PERIOD = 20ns;
  localparam logic [31:0] MIE_ALL = 32'h0000_0888;

  logic        clk, rst;
  csr_op_e     op;
  logic [11:0] addr;
  logic        write, commit, illegal;
  logic [31:0] operand, rdata;
  logic        trap, trap_is_irq, mret, retire;
  logic [4:0]  trap_cause, irq_cause;
  logic [31:0] trap_pc, trap_value, mtvec, mepc;
  logic        ext, sw, tmr, irq, wake;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  csr dut (
      .clk_i(clk), .rst_i(rst), .op_i(op), .addr_i(addr), .write_i(write), .operand_i(operand),
      .commit_i(commit), .rdata_o(rdata), .illegal_o(illegal), .trap_i(trap),
      .trap_is_irq_i(trap_is_irq), .trap_cause_i(trap_cause), .trap_pc_i(trap_pc),
      .trap_value_i(trap_value), .mret_i(mret), .mtvec_o(mtvec), .mepc_o(mepc),
      .irq_external_i(ext), .irq_software_i(sw), .irq_timer_i(tmr), .irq_o(irq),
      .irq_cause_o(irq_cause), .irq_wake_o(wake), .retire_i(retire)
  );

  // One CSR instruction. want_old is the value it must return.
  task automatic access(input csr_op_e op_value, input logic [11:0] addr_value,
                        input logic [31:0] value);
    op      = op_value;
    addr    = addr_value;
    operand = value;
    write   = 1'b1;
    commit  = 1'b1;
    @(negedge clk);
    commit = 1'b0;
    write  = 1'b0;
    op     = CSR_NONE;
  endtask

  task automatic check_read(input logic [11:0] addr_value, input logic [31:0] want);
    op    = CSR_SET;
    write = 1'b0;
    addr  = addr_value;
    #1;
    check_eq($sformatf("CSR 0x%03x", addr_value), rdata, want);
    check_eq($sformatf("CSR 0x%03x is readable", addr_value), 32'(illegal), 0);
    op = CSR_NONE;
  endtask

  task automatic enter_trap(input logic is_irq, input logic [4:0] cause, input logic [31:0] pc,
                            input logic [31:0] value);
    trap        = 1'b1;
    trap_is_irq = is_irq;
    trap_cause  = cause;
    trap_pc     = pc;
    trap_value  = value;
    @(negedge clk);
    trap = 1'b0;
  endtask

  task automatic test_reset_values();
    check_read(CSR_MSTATUS, 32'h0000_1800);
    check_read(CSR_MIE, 0);
    check_read(CSR_MTVEC, 0);
    check_read(CSR_MSCRATCH, 0);
    check_read(CSR_MEPC, 0);
    check_read(CSR_MCAUSE, 0);
    check_read(CSR_MTVAL, 0);
    check_read(CSR_MINSTRET, 0);
    check_eq("no interrupt after reset", 32'({irq, wake}), 0);
  endtask

  task automatic test_write();
    logic [11:0] full_width[2] = '{CSR_MSCRATCH, CSR_MTVAL};
    foreach (full_width[i]) begin
      access(CSR_WRITE, full_width[i], 32'hA5A5_0FF0);
      check_read(full_width[i], 32'hA5A5_0FF0);
      access(CSR_WRITE, full_width[i], 32'h5A5A_F00F);
      check_read(full_width[i], 32'h5A5A_F00F);
    end
    check_read(CSR_MIE, 0);
  endtask

  task automatic test_set_clear();
    access(CSR_WRITE, CSR_MSCRATCH, 32'h0F0F_0000);
    access(CSR_SET, CSR_MSCRATCH, 32'h0000_00FF);
    check_read(CSR_MSCRATCH, 32'h0F0F_00FF);
    access(CSR_CLEAR, CSR_MSCRATCH, 32'h0F00_000F);
    check_read(CSR_MSCRATCH, 32'h000F_00F0);
  endtask

  // An instruction that is cancelled by a trap or a stall must not write.
  task automatic test_commit();
    access(CSR_WRITE, CSR_MSCRATCH, 32'h1234_5678);
    op      = CSR_WRITE;
    addr    = CSR_MSCRATCH;
    operand = 32'hFFFF_FFFF;
    write   = 1'b1;
    commit  = 1'b0;
    repeat (2) @(negedge clk);
    write = 1'b0;
    check_read(CSR_MSCRATCH, 32'h1234_5678);
  endtask

  task automatic test_fixed_values();
    check_read(CSR_MISA, 32'h4000_0100);
    check_read(CSR_MSTATUSH, 0);
    check_read(CSR_MCOUNTINHIBIT, 0);
    check_read(CSR_MVENDORID, 0);
    check_read(CSR_MARCHID, 0);
    check_read(CSR_MIMPID, 0);
    check_read(CSR_MHARTID, 0);
    check_read(CSR_MCONFIGPTR, 0);
    access(CSR_WRITE, CSR_MISA, 32'hFFFF_FFFF);  // legal, but ignored
    check_read(CSR_MISA, 32'h4000_0100);
    access(CSR_WRITE, 12'hB1F, 32'hFFFF_FFFF);
    check_read(12'hB1F, 0);
  endtask

  task automatic test_read_only();
    logic [11:0] registers[5] = '{CSR_MVENDORID, CSR_MARCHID, CSR_MIMPID, CSR_MHARTID,
                                  CSR_MCONFIGPTR};
    foreach (registers[i]) begin
      addr  = registers[i];
      op    = CSR_WRITE;
      write = 1'b1;
      #1;
      check_eq($sformatf("write to 0x%03x is illegal", addr), 32'(illegal), 1);
      op    = CSR_SET;
      write = 1'b0;
      #1;
      check_eq($sformatf("read of 0x%03x is legal", addr), 32'(illegal), 0);
    end
    op = CSR_NONE;
  endtask

  task automatic test_unknown();
    logic want;
    op    = CSR_SET;
    write = 1'b0;
    for (int unsigned i = 0; i < 4096; i++) begin
      addr = 12'(i);
      want = addr inside {12'h300, 12'h301, 12'h304, 12'h305, 12'h310, 12'h320, [12'h323:12'h33F],
                          [12'h340:12'h344], 12'hB00, [12'hB02:12'hB1F], 12'hB80, [12'hB82:12'hB9F],
                          [12'hF11:12'hF15]};
      #1;
      check_eq($sformatf("CSR 0x%03x exists", addr), 32'(!illegal), 32'(want));
    end
    op = CSR_NONE;
  endtask

  task automatic test_legal_values();
    access(CSR_WRITE, CSR_MSTATUS, 32'hFFFF_FFFF);
    check_read(CSR_MSTATUS, 32'h0000_1888);
    access(CSR_WRITE, CSR_MSTATUS, 32'h0000_0000);
    check_read(CSR_MSTATUS, 32'h0000_1800);
    access(CSR_WRITE, CSR_MIE, 32'hFFFF_FFFF);
    check_read(CSR_MIE, MIE_ALL);
    access(CSR_WRITE, CSR_MTVEC, 32'h8000_0007);
    check_read(CSR_MTVEC, 32'h8000_0004);
    access(CSR_WRITE, CSR_MEPC, 32'h8000_1237);
    check_read(CSR_MEPC, 32'h8000_1234);
    access(CSR_WRITE, CSR_MCAUSE, 32'hFFFF_FFFF);
    check_read(CSR_MCAUSE, 32'h8000_001F);
    access(CSR_WRITE, CSR_MIP, 32'hFFFF_FFFF);
    check_read(CSR_MIP, 0);
  endtask

  task automatic test_mcycle();
    access(CSR_WRITE, CSR_MCYCLEH, 32'd7);
    access(CSR_WRITE, CSR_MCYCLE, 32'hFFFF_FFFE);
    check_read(CSR_MCYCLE, 32'hFFFF_FFFE);
    @(negedge clk);
    check_read(CSR_MCYCLE, 32'hFFFF_FFFF);
    check_read(CSR_MCYCLEH, 32'd7);
    @(negedge clk);
    check_read(CSR_MCYCLE, 32'd0);
    check_read(CSR_MCYCLEH, 32'd8);
  endtask

  task automatic test_minstret();
    repeat (3) @(negedge clk);
    check_read(CSR_MINSTRET, 0);
    retire = 1'b1;
    repeat (5) @(negedge clk);
    retire = 1'b0;
    repeat (2) @(negedge clk);
    check_read(CSR_MINSTRET, 32'd5);
    retire = 1'b1;  // the writing instruction itself is not counted
    access(CSR_WRITE, CSR_MINSTRET, 32'hFFFF_FFFF);
    check_read(CSR_MINSTRET, 32'hFFFF_FFFF);
    @(negedge clk);
    retire = 1'b0;
    check_read(CSR_MINSTRET, 32'd0);
    check_read(CSR_MINSTRETH, 32'd1);
  endtask

  task automatic test_trap_entry();
    access(CSR_WRITE, CSR_MTVEC, 32'h8000_0100);
    access(CSR_WRITE, CSR_MSTATUS, 32'h0000_0008);
    enter_trap(1'b0, EXC_LOAD_FAULT, 32'h8000_0044, 32'h1000_0003);
    check_read(CSR_MEPC, 32'h8000_0044);
    check_read(CSR_MCAUSE, 32'd5);
    check_read(CSR_MTVAL, 32'h1000_0003);
    check_read(CSR_MSTATUS, 32'h0000_1880);
    check_eq("trap vector", mtvec, 32'h8000_0100);
    check_eq("return address", mepc, 32'h8000_0044);
    enter_trap(1'b1, IRQ_TIMER, 32'h8000_0048, 32'h0);
    check_read(CSR_MCAUSE, 32'h8000_0007);
    check_read(CSR_MSTATUS, 32'h0000_1800);
  endtask

  task automatic test_mret();
    access(CSR_WRITE, CSR_MSTATUS, 32'h0000_0008);
    enter_trap(1'b0, EXC_ECALL_M, 32'h8000_0000, 32'h0);
    mret = 1'b1;
    @(negedge clk);
    mret = 1'b0;
    check_read(CSR_MSTATUS, 32'h0000_1888);
    access(CSR_WRITE, CSR_MSTATUS, 32'h0000_0000);
    enter_trap(1'b0, EXC_ECALL_M, 32'h8000_0000, 32'h0);
    mret = 1'b1;
    @(negedge clk);
    mret = 1'b0;
    check_read(CSR_MSTATUS, 32'h0000_1880);
  endtask

  // All combinations of pending, enable and global enable.
  task automatic test_interrupts();
    logic [2:0]  pending, enabled, both;
    logic [4:0]  want_cause;
    for (int unsigned i = 0; i < 128; i++) begin
      {pending, enabled} = 6'(i);
      both = pending & enabled;
      access(CSR_WRITE, CSR_MIE, {20'b0, enabled[2], 3'b0, enabled[1], 3'b0, enabled[0], 3'b0});
      access(CSR_WRITE, CSR_MSTATUS, i[6] ? 32'h8 : 32'h0);
      {ext, tmr, sw} = pending;
      #1;
      check_eq("wake", 32'(wake), 32'(both != 0));
      check_eq("interrupt", 32'(irq), 32'(both != 0 && i[6]));
      want_cause = both[2] ? 5'd11 : both[0] ? 5'd3 : 5'd7;
      if (both != 0) check_eq("highest priority", 32'(irq_cause), 32'(want_cause));
      check_read(CSR_MIP, {20'b0, pending[2], 3'b0, pending[1], 3'b0, pending[0], 3'b0});
    end
  endtask

  // Trap entry uses the same registers as CSR writes and must win.
  task automatic test_trap_priority();
    access(CSR_WRITE, CSR_MEPC, 32'h8000_0000);
    op      = CSR_WRITE;
    addr    = CSR_MEPC;
    operand = 32'h1111_1110;
    write   = 1'b1;
    commit  = 1'b1;
    enter_trap(1'b0, EXC_ILLEGAL, 32'h8000_0200, 32'h0);
    commit = 1'b0;
    check_read(CSR_MEPC, 32'h8000_0200);
  endtask

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    {write, commit, trap, trap_is_irq, mret, retire, ext, sw, tmr} = '0;
    op         = CSR_NONE;
    addr       = '0;
    operand    = '0;
    trap_cause = '0;
    trap_pc    = '0;
    trap_value = '0;
    rst        = 1'b1;
    repeat (2) @(negedge clk);
    rst = 1'b0;
    case (case_name)
      "reset_values":  test_reset_values();
      "write":         test_write();
      "set_clear":     test_set_clear();
      "commit":        test_commit();
      "fixed_values":  test_fixed_values();
      "read_only":     test_read_only();
      "unknown":       test_unknown();
      "legal_values":  test_legal_values();
      "mcycle":        test_mcycle();
      "minstret":      test_minstret();
      "trap_entry":    test_trap_entry();
      "mret":          test_mret();
      "interrupts":    test_interrupts();
      "trap_priority": test_trap_priority();
      default:         $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
