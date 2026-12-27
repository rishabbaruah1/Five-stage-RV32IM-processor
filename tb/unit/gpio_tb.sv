// Unit tests for the GPIO peripheral (suite U-GPIO).
module gpio_tb;
  import tb_pkg::*;

  localparam time CLK_PERIOD = 20ns;
  localparam logic [15:0] IN = 16'h00;
  localparam logic [15:0] OUT = 16'h04;
  localparam logic [15:0] OE = 16'h08;
  localparam logic [15:0] SET = 16'h0C;
  localparam logic [15:0] CLR = 16'h10;
  localparam logic [15:0] RISE_IE = 16'h14;
  localparam logic [15:0] FALL_IE = 16'h18;
  localparam logic [15:0] IRQ_STAT = 16'h1C;

  logic        clk, rst;
  logic        psel, penable, pwrite, pslverr;
  logic [15:0] paddr;
  logic [31:0] pwdata, prdata;
  logic [31:0] pin_in, pin_out, pin_oe;
  logic        irq;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  apb_driver apb (
      .clk_i(clk), .psel_o(psel), .penable_o(penable), .pwrite_o(pwrite), .paddr_o(paddr),
      .pwdata_o(pwdata), .pslverr_i(pslverr), .prdata_i(prdata)
  );

  gpio dut (
      .clk_i(clk), .rst_i(rst), .psel_i(psel), .penable_i(penable), .pwrite_i(pwrite),
      .paddr_i(paddr), .pwdata_i(pwdata), .pslverr_o(pslverr), .prdata_o(prdata),
      .pin_i(pin_in), .pin_o(pin_out), .pin_oe_o(pin_oe), .irq_o(irq)
  );

  // Lets a pin change pass the synchronizer and the edge detector.
  task automatic settle();
    repeat (4) @(posedge clk);
    #1;
  endtask

  task automatic test_reset();
    for (int unsigned i = 0; i < 8; i++) apb.check("reset value", 16'(4 * i), 0);
    check_eq("pins", pin_out, 0);
    check_eq("pins are inputs", pin_oe, 0);
    check_eq("no interrupt", 32'(irq), 0);
  endtask

  task automatic test_output();
    apb.write(OUT, 32'hA5A5_1234);
    check_eq("pins", pin_out, 32'hA5A5_1234);
    apb.check("OUT reads back", OUT, 32'hA5A5_1234);
    check_eq("OE unchanged", pin_oe, 0);
  endtask

  task automatic test_direction();
    apb.write(OE, 32'h0FF0_00FF);
    check_eq("output enables", pin_oe, 32'h0FF0_00FF);
    apb.check("OE reads back", OE, 32'h0FF0_00FF);
    check_eq("OUT unchanged", pin_out, 0);
  endtask

  task automatic test_set();
    apb.write(OUT, 32'h0000_00F0);
    apb.write(SET, 32'h8000_0011);
    check_eq("only the given bits are set", pin_out, 32'h8000_00F1);
    apb.write(SET, 32'h0);
    check_eq("zero sets nothing", pin_out, 32'h8000_00F1);
    apb.check("SET reads as zero", SET, 0);
  endtask

  task automatic test_clear();
    apb.write(OUT, 32'hFFFF_FFFF);
    apb.write(CLR, 32'h8000_0011);
    check_eq("only the given bits are cleared", pin_out, 32'h7FFF_FFEE);
    apb.write(CLR, 32'h0);
    check_eq("zero clears nothing", pin_out, 32'h7FFF_FFEE);
    apb.check("CLR reads as zero", CLR, 0);
  endtask

  task automatic test_input();
    pin_in = 32'hC3C3_9669;
    settle();
    apb.check("pin values", IN, 32'hC3C3_9669);
    fork
      apb.check("a new value is not visible before two clock edges", IN, 32'hC3C3_9669);
      begin
        @(posedge clk);
        #2 pin_in = 32'h0;
      end
    join
    pin_in = 32'hC3C3_9669;
    settle();
    apb.write(IN, 32'hFFFF_FFFF);
    apb.check("IN ignores writes", IN, 32'hC3C3_9669);
  endtask

  task automatic test_rising();
    apb.write(RISE_IE, 32'h0000_0010);
    pin_in = 32'h0000_0010;
    settle();
    check_eq("interrupt on a rising edge", 32'(irq), 1);
    apb.check("status", IRQ_STAT, 32'h10);
    apb.write(IRQ_STAT, 32'h10);
    pin_in = 32'h0;
    settle();
    check_eq("no interrupt on a falling edge", 32'(irq), 0);
  endtask

  task automatic test_falling();
    pin_in = 32'h0000_0020;
    settle();
    apb.write(FALL_IE, 32'h0000_0020);
    check_eq("no interrupt without an edge", 32'(irq), 0);
    pin_in = 32'h0;
    settle();
    apb.check("status after a falling edge", IRQ_STAT, 32'h20);
    apb.write(IRQ_STAT, 32'h20);
    pin_in = 32'h0000_0020;
    settle();
    check_eq("no interrupt on a rising edge", 32'(irq), 0);
  endtask

  task automatic test_both_edges();
    apb.write(RISE_IE, 32'h1);
    apb.write(FALL_IE, 32'h1);
    repeat (4) begin
      pin_in[0] = ~pin_in[0];
      settle();
      apb.check("every edge is seen", IRQ_STAT, 32'h1);
      apb.write(IRQ_STAT, 32'h1);
    end
  endtask

  task automatic test_disabled();
    apb.write(RISE_IE, 32'h0000_0001);
    pin_in = 32'hFFFF_FFFE;
    settle();
    pin_in = 32'h0;
    settle();
    apb.check("edges on disabled pins are not recorded", IRQ_STAT, 0);
    check_eq("no interrupt", 32'(irq), 0);
  endtask

  task automatic test_write_one_to_clear();
    apb.write(RISE_IE, 32'hFFFF_FFFF);
    pin_in = 32'h0000_000F;
    settle();
    apb.write(IRQ_STAT, 32'h0000_0005);
    apb.check("only the written bits are cleared", IRQ_STAT, 32'h0000_000A);
    check_eq("interrupt stays while a bit is set", 32'(irq), 1);
    apb.write(IRQ_STAT, 32'h0000_000A);
    check_eq("interrupt ends with the last bit", 32'(irq), 0);
  endtask

  // At delay 0 the new edge is recorded in the same cycle as the clear; larger
  // delays move it later. It must be reported every time.
  task automatic test_clear_race();
    apb.write(RISE_IE, 32'h1);
    for (int unsigned delay = 0; delay < 8; delay++) begin
      pin_in = 32'h1;
      settle();
      pin_in = 32'h0;
      settle();
      fork
        apb.write(IRQ_STAT, 32'h1);
        begin
          repeat (delay) @(posedge clk);
          #2 pin_in = 32'h1;
        end
      join
      settle();
      apb.check($sformatf("edge %0d cycles later is kept", delay), IRQ_STAT, 32'h1);
      apb.write(IRQ_STAT, 32'h1);
      pin_in = 32'h0;
      settle();
    end
  endtask

  task automatic test_random();
    logic [31:0] model_out = 0;
    logic [31:0] model_oe = 0;
    logic [31:0] value;
    repeat (300) begin
      value = $urandom;
      case ($urandom_range(3))
        0: begin apb.write(OUT, value); model_out = value; end
        1: begin apb.write(SET, value); model_out |= value; end
        2: begin apb.write(CLR, value); model_out &= ~value; end
        default: begin apb.write(OE, value); model_oe = value; end
      endcase
      check_eq("pins against model", pin_out, model_out);
      check_eq("direction against model", pin_oe, model_oe);
    end
  endtask

  task automatic test_undefined();
    apb.check_undefined(16'h0020);
    apb.check_undefined(16'h0FFC);
  endtask

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    pin_in = '0;
    rst = 1'b1;
    repeat (3) @(posedge clk);
    #1 rst = 1'b0;
    case (case_name)
      "reset":                 test_reset();
      "output":                test_output();
      "direction":             test_direction();
      "set":                   test_set();
      "clear":                 test_clear();
      "input":                 test_input();
      "rising":                test_rising();
      "falling":               test_falling();
      "both_edges":            test_both_edges();
      "disabled":              test_disabled();
      "write_one_to_clear":    test_write_one_to_clear();
      "clear_race":            test_clear_race();
      "random":                test_random();
      "undefined":             test_undefined();
      default:                 $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
