// Tests the board wrapper through its pins only, so the same testbench also runs
// on the netlist that Vivado writes after synthesis (define NETLIST).
module basys3_tb #(
    parameter string PROGRAM = "program.mem"
);
  import tb_pkg::*;

  localparam time CLK_PERIOD = 10ns;
  localparam time BIT_TIME = 8681ns;  // 115,200 baud

  logic        clk, btn_reset;
  logic [7:0]  switches, pmod_drive, pmod_drive_enable;
  logic [3:0]  buttons;  // down, right, left, up
  logic [11:0] leds;
  wire  [7:0]  pmod;
  logic        rxd, txd;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  for (genvar i = 0; i < 8; i++) begin : g_pmod
    assign pmod[i] = pmod_drive_enable[i] ? pmod_drive[i] : 1'bz;
  end

  basys3_top
`ifndef NETLIST
      #(.ROM_INIT("build/fw/boot/boot.hex"), .RAM_INIT(PROGRAM))
`endif
  dut (
      .clk_100mhz_i(clk), .btn_reset_i(btn_reset), .switches_i(switches), .btn_up_i(buttons[0]),
      .btn_left_i(buttons[1]), .btn_right_i(buttons[2]), .btn_down_i(buttons[3]), .leds_o(leds),
      .pmod_ja_io(pmod), .uart_rxd_i(rxd), .uart_txd_o(txd)
  );

  uart_model peer (.line_o(rxd), .line_i(txd));

  // Reads the serial line until the text appears.
  task automatic wait_for_text(input string text);
    string      got;
    logic [7:0] data;
    logic       valid;
    got = "";
    while (got != text) begin
      peer.receive(data, valid, BIT_TIME);
      if (!valid) report_error("framing error");
      $write("%c", data);
      got = {got, string'(data)};
      if (got.len() > text.len()) got = got.substr(1, got.len() - 1);
    end
    count_check();
  endtask

  task automatic command(input string text, input string answer);
    fork
      begin
        foreach (text[i]) peer.send(text[i], BIT_TIME);
        peer.send(8'h0D, BIT_TIME);
      end
      wait_for_text({answer, "\015\n> "});
    join
  endtask

  // For the self-test program.
  task automatic test_selftest();
    wait_for_text("Self-test passed\015\n");
    #(100us);
    check_eq("only the finished LED is on", 32'(leds), 32'h800);
  endtask

  // For the monitor program. Checks that every pin reaches its GPIO bit.
  task automatic test_pins();
    wait_for_text("> ");
    switches = 8'h53;
    buttons  = 4'b1001;
    pmod_drive        = 8'hC6;
    pmod_drive_enable = 8'hFF;
    command("r 10001000", "10001000: 0c695300");
    switches = 8'h2C;
    buttons  = 4'b0110;
    pmod_drive = 8'h39;
    command("r 10001000", "10001000: 03962c00");
    command("w 10001004 500000a5", "w 10001004 500000a5");
    check_eq("LEDs", 32'(leds), 32'h5A5);
    pmod_drive_enable = 8'h0F;  // the board drives the upper half of the Pmod
    command("w 10001008 ff0000ff", "w 10001008 ff0000ff");
    command("w 10001004 a600005a", "w 10001004 a600005a");
    check_eq("LEDs, inverted pattern", 32'(leds), 32'hA5A);
    check_eq("Pmod outputs", 32'(pmod[7:4]), 32'h6);
    btn_reset = 1'b1;
    #(1us);
    btn_reset = 1'b0;
    check_eq("reset turns the LEDs off", 32'(leds), 0);
    wait_for_text("monitor, h for help\015\n> ");
  endtask

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "selftest";
    btn_reset         = 1'b0;
    switches          = '0;
    buttons           = '0;
    pmod_drive        = '0;
    pmod_drive_enable = '0;
    case (case_name)
      "selftest": test_selftest();
      "pins":     test_pins();
      default:    $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
