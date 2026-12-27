// Unit tests for the interrupt controller and system information registers (suite U-INTC).
module intc_tb;
  import tb_pkg::*;

  localparam time CLK_PERIOD = 20ns;
  localparam logic [15:0] PENDING = 16'h00;
  localparam logic [15:0] ENABLE = 16'h04;
  localparam logic [15:0] ID = 16'h00;
  localparam logic [15:0] CLK_HZ = 16'h04;
  localparam logic [15:0] SCRATCH = 16'h08;
  localparam logic [15:0] TEST = 16'h0C;

  logic        clk, rst;
  logic        psel, penable, pwrite, pslverr;
  logic [15:0] paddr;
  logic [31:0] pwdata, prdata;
  logic [1:0]  requests;
  logic        irq;
  // The second slave shares the bus signals but has its own select.
  logic        info_psel, info_penable, info_pwrite, info_pslverr;
  logic [15:0] info_paddr;
  logic [31:0] info_pwdata, info_prdata, test_result;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  apb_driver apb (
      .clk_i(clk), .psel_o(psel), .penable_o(penable), .pwrite_o(pwrite), .paddr_o(paddr),
      .pwdata_o(pwdata), .pslverr_i(pslverr), .prdata_i(prdata)
  );

  intc dut (
      .clk_i(clk), .rst_i(rst), .psel_i(psel), .penable_i(penable), .pwrite_i(pwrite),
      .paddr_i(paddr), .pwdata_i(pwdata), .pslverr_o(pslverr), .prdata_o(prdata),
      .irq_i(requests), .irq_o(irq)
  );

  apb_driver info (
      .clk_i(clk), .psel_o(info_psel), .penable_o(info_penable), .pwrite_o(info_pwrite),
      .paddr_o(info_paddr), .pwdata_o(info_pwdata), .pslverr_i(info_pslverr),
      .prdata_i(info_prdata)
  );

  sysinfo #(.CLK_HZ(32'd12_345_678)) dut_info (
      .clk_i(clk), .rst_i(rst), .psel_i(info_psel), .penable_i(info_penable),
      .pwrite_i(info_pwrite), .paddr_i(info_paddr), .pwdata_i(info_pwdata),
      .pslverr_o(info_pslverr), .prdata_o(info_prdata), .test_o(test_result)
  );

  task automatic test_pending();
    for (int unsigned i = 0; i < 4; i++) begin
      requests = 2'(i);
      apb.check("pending follows the request lines", PENDING, i);
      apb.write(PENDING, 32'h0);
      apb.check("pending ignores writes", PENDING, i);
      check_eq("nothing is enabled after reset", 32'(irq), 0);
    end
  endtask

  task automatic test_enable();
    for (int unsigned i = 0; i < 16; i++) begin
      requests = 2'(i);
      apb.write(ENABLE, i >> 2);
      check_eq("request reaches the core only if enabled", 32'(irq), 32'((i[1:0] & i[3:2]) != 0));
    end
  endtask

  // A level request ends when the peripheral ends it, with no acknowledge.
  task automatic test_level();
    apb.write(ENABLE, 32'h1);
    requests = 2'b01;
    repeat (5) @(posedge clk);
    #1 check_eq("active while requested", 32'(irq), 1);
    requests = 2'b00;
    #1 check_eq("ends with the request", 32'(irq), 0);
  endtask

  task automatic test_reserved();
    apb.check("reset value", ENABLE, 0);
    apb.write(ENABLE, 32'hFFFF_FFFF);
    apb.check("unused enable bits read as zero", ENABLE, 32'h3);
    apb.check_undefined(16'h0008);
  endtask

  task automatic test_identity();
    info.check("ID", ID, 32'h5256_3332);
    info.check("clock rate parameter", CLK_HZ, 32'd12_345_678);
    info.write(ID, 32'h0);
    info.write(CLK_HZ, 32'h0);
    info.check("ID ignores writes", ID, 32'h5256_3332);
    info.check("clock rate ignores writes", CLK_HZ, 32'd12_345_678);
  endtask

  task automatic test_scratch();
    info.check("reset value", SCRATCH, 0);
    for (int unsigned i = 0; i < 32; i++) begin
      info.write(SCRATCH, 32'd1 << i);
      info.check("walking one", SCRATCH, 32'd1 << i);
    end
    info.check("TEST is separate", TEST, 0);
  endtask

  task automatic test_result_register();
    info.check("reset value", TEST, 0);
    info.write(TEST, 32'd7);
    check_eq("visible to the testbench", test_result, 32'd7);
    info.check("reads back", TEST, 32'd7);
  endtask

  task automatic test_info_undefined();
    info.check_undefined(16'h0010);
    info.check_undefined(16'h0FFC);
  endtask

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    requests = '0;
    rst = 1'b1;
    repeat (3) @(posedge clk);
    #1 rst = 1'b0;
    case (case_name)
      "pending":               test_pending();
      "enable":                test_enable();
      "level":                 test_level();
      "reserved":              test_reserved();
      "identity":              test_identity();
      "scratch":               test_scratch();
      "result_register":       test_result_register();
      "info_undefined":        test_info_undefined();
      default:                 $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
