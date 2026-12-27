// Unit tests for the machine timer and software interrupt (suite U-TMR).
module timer_tb;
  import tb_pkg::*;

  localparam time CLK_PERIOD = 20ns;
  localparam logic [15:0] MSIP = 16'h0000;
  localparam logic [15:0] MTIMECMP_LO = 16'h4000;
  localparam logic [15:0] MTIMECMP_HI = 16'h4004;
  localparam logic [15:0] MTIME_LO = 16'hBFF8;
  localparam logic [15:0] MTIME_HI = 16'hBFFC;

  logic        clk, rst;
  logic        psel, penable, pwrite, pslverr;
  logic [15:0] paddr;
  logic [31:0] pwdata, prdata;
  logic        irq_timer, irq_software;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  apb_driver apb (
      .clk_i(clk), .psel_o(psel), .penable_o(penable), .pwrite_o(pwrite), .paddr_o(paddr),
      .pwdata_o(pwdata), .pslverr_i(pslverr), .prdata_i(prdata)
  );

  timer dut (
      .clk_i(clk), .rst_i(rst), .psel_i(psel), .penable_i(penable), .pwrite_i(pwrite),
      .paddr_i(paddr), .pwdata_i(pwdata), .pslverr_o(pslverr), .prdata_o(prdata),
      .irq_timer_o(irq_timer), .irq_software_o(irq_software)
  );

  task automatic test_reset();
    apb.check("msip", MSIP, 0);
    apb.check("mtimecmp low", MTIMECMP_LO, 32'hFFFF_FFFF);
    apb.check("mtimecmp high", MTIMECMP_HI, 32'hFFFF_FFFF);
    apb.check("mtime high", MTIME_HI, 0);
    check_eq("no interrupts", 32'({irq_timer, irq_software}), 0);
  endtask

  // Two reads that are a known number of cycles apart.
  task automatic test_count();
    logic [31:0] first, second;
    apb.read(MTIME_LO, first);
    repeat (97) @(posedge clk);
    apb.read(MTIME_LO, second);
    check_eq("cycles between reads", second - first, 100);  // 97 + 3 for the read itself
  endtask

  task automatic test_write_time();
    logic [31:0] value;
    apb.write(MTIME_HI, 32'h0000_0012);
    apb.write(MTIME_LO, 32'h5000_0000);
    apb.read(MTIME_LO, value);
    check_eq("time continues from the written value", 32'(value - 32'h5000_0000 < 10), 1);
    apb.check("upper half", MTIME_HI, 32'h0000_0012);
    apb.write(MTIME_HI, 32'h0000_0034);
    apb.read(MTIME_LO, value);
    check_eq("writing the upper half keeps the lower half", 32'(value - 32'h5000_0000 < 20), 1);
  endtask

  task automatic test_rollover();
    logic [31:0] value;
    apb.write(MTIME_HI, 32'd6);
    apb.write(MTIME_LO, 32'hFFFF_FFF0);
    repeat (32) @(posedge clk);
    apb.check("carry into the upper half", MTIME_HI, 32'd7);
    apb.read(MTIME_LO, value);
    check_eq("lower half restarted", 32'(value < 64), 1);
  endtask

  // The interrupt must rise exactly one cycle after mtime reaches the deadline.
  task automatic test_compare_exact();
    logic [63:0] deadline;
    apb.write(MTIMECMP_HI, 32'd0);
    deadline = dut.mtime + 64'd50;
    apb.write(MTIMECMP_LO, deadline[31:0]);
    while (dut.mtime != deadline) begin
      check_eq("no interrupt before the deadline", 32'(irq_timer), 0);
      @(posedge clk);
      #1;
    end
    check_eq("not in the same cycle", 32'(irq_timer), 0);
    @(posedge clk);
    #1;
    check_eq("interrupt one cycle after the deadline", 32'(irq_timer), 1);
    repeat (20) @(posedge clk);
    #1 check_eq("interrupt stays active", 32'(irq_timer), 1);
  endtask

  task automatic test_rearm();
    apb.write(MTIMECMP_HI, 32'd0);
    apb.write(MTIMECMP_LO, 32'd0);
    @(posedge clk);
    #1 check_eq("deadline in the past", 32'(irq_timer), 1);
    apb.write(MTIMECMP_LO, 32'h0010_0000);
    @(posedge clk);
    #1 check_eq("a later deadline clears the interrupt", 32'(irq_timer), 0);
  endtask

  // Moving the deadline from 0x0_FFFFFFF0 to 0x1_00000010 in the wrong order
  // passes through a time in the past. The documented order must not.
  task automatic test_safe_update();
    apb.write(MTIME_HI, 32'd0);
    apb.write(MTIME_LO, 32'hFFFF_0000);
    apb.write(MTIMECMP_HI, 32'd0);
    apb.write(MTIMECMP_LO, 32'hFFFF_FFF0);
    fork
      begin
        apb.write(MTIMECMP_LO, 32'hFFFF_FFFF);
        apb.write(MTIMECMP_HI, 32'd1);
        apb.write(MTIMECMP_LO, 32'h0000_0010);
      end
      repeat (15) begin
        @(negedge clk);
        check_eq("no false interrupt during the update", 32'(irq_timer), 0);
      end
    join
  endtask

  task automatic test_upper_half();
    apb.write(MTIMECMP_LO, 32'd0);
    apb.write(MTIMECMP_HI, 32'd3);
    apb.write(MTIME_HI, 32'd2);
    repeat (2) @(posedge clk);
    #1 check_eq("upper half below the deadline", 32'(irq_timer), 0);
    apb.write(MTIME_HI, 32'd3);
    repeat (2) @(posedge clk);
    #1 check_eq("upper half at the deadline", 32'(irq_timer), 1);
  endtask

  task automatic test_software();
    apb.write(MSIP, 32'hFFFF_FFFF);
    check_eq("software interrupt set", 32'(irq_software), 1);
    apb.check("only bit 0 exists", MSIP, 32'd1);
    check_eq("timer interrupt not affected", 32'(irq_timer), 0);
    apb.write(MSIP, 32'd0);
    check_eq("software interrupt cleared", 32'(irq_software), 0);
  endtask

  task automatic test_undefined();
    apb.check_undefined(16'h0004);
    apb.check_undefined(16'h4008);
    apb.check_undefined(16'hBFF4);
    apb.check_undefined(16'hC000);
    apb.check_undefined(16'hFFFC);
  endtask

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    rst = 1'b1;
    repeat (3) @(posedge clk);
    #1 rst = 1'b0;
    case (case_name)
      "reset":                 test_reset();
      "count":                 test_count();
      "write_time":            test_write_time();
      "rollover":              test_rollover();
      "compare_exact":         test_compare_exact();
      "rearm":                 test_rearm();
      "safe_update":           test_safe_update();
      "upper_half":            test_upper_half();
      "software":              test_software();
      "undefined":             test_undefined();
      default:                 $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
