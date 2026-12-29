// Board wrapper for the Digilent Basys 3 (XC7A35T-1CPG236C): clock generator,
// reset and pin assignment. Everything else is in soc_top.
module basys3_top #(
    // build.tcl adds files with these names. Vivado cannot override string parameters.
    parameter ROM_INIT = "boot.mem",
    parameter RAM_INIT = "program.mem"
) (
    input  logic        clk_100mhz_i,
    input  logic        btn_reset_i,     // center button
    input  logic [7:0]  switches_i,      // switch 7 selects the boot loader
    input  logic        btn_up_i,
    input  logic        btn_left_i,
    input  logic        btn_right_i,
    input  logic        btn_down_i,
    output logic [11:0] leds_o,
    inout  wire  [7:0]  pmod_ja_io,
    input  logic        uart_rxd_i,
    output logic        uart_txd_o
);

  // ---- Clock: 100 MHz to 50, 40 or 25 MHz ---------------------------------------

`ifdef PIPE40
  localparam logic [31:0] SYS_HZ = 32'd40_000_000;
  localparam real DIVIDER = 25.0;
`elsif PIPE25
  localparam logic [31:0] SYS_HZ = 32'd25_000_000;
  localparam real DIVIDER = 40.0;
`else
  localparam logic [31:0] SYS_HZ = 32'd50_000_000;
  localparam real DIVIDER = 20.0;
`endif
  logic clk_unbuffered, clk_feedback, clk, locked;

  MMCME2_BASE #(
      .CLKIN1_PERIOD(10.0),
      .CLKFBOUT_MULT_F(10.0),
      .CLKOUT0_DIVIDE_F(DIVIDER)
  ) u_mmcm (
      .CLKIN1(clk_100mhz_i),
      .CLKFBIN(clk_feedback),
      .CLKFBOUT(clk_feedback),
      .CLKOUT0(clk_unbuffered),
      .LOCKED(locked),
      .PWRDWN(1'b0),
      .RST(1'b0)
  );

  BUFG u_clk_buffer (.I(clk_unbuffered), .O(clk));

  // ---- Reset -------------------------------------------------------------------

  logic rst;
  reset_sync u_reset_sync (.clk_i(clk), .async_rst_i(btn_reset_i || !locked), .rst_o(rst));

  // ---- Pins, see docs/registers.md -----------------------------------------------

  logic [31:0] gpio_in, gpio_out, gpio_oe;
  logic [7:0]  pmod_in;

  assign gpio_in = {4'b0, pmod_in, btn_down_i, btn_right_i, btn_left_i, btn_up_i, switches_i, 8'b0};
  assign leds_o  = {gpio_out[31:28], gpio_out[7:0]} & {gpio_oe[31:28], gpio_oe[7:0]};

  for (genvar i = 0; i < 8; i++) begin : g_pmod
    IOBUF u_pad (
        .I(gpio_out[20+i]), .O(pmod_in[i]), .T(!gpio_oe[20+i]), .IO(pmod_ja_io[i])
    );
  end

  logic [31:0] test_result;  // for simulation only
  logic        unused;
  assign unused = &{1'b0, gpio_out[19:8], gpio_oe[19:8], test_result};

  soc_top #(.CLK_HZ(SYS_HZ), .ROM_INIT(ROM_INIT), .RAM_INIT(RAM_INIT)) u_soc (
      .clk_i(clk), .rst_i(rst), .uart_rxd_i(uart_rxd_i), .uart_txd_o(uart_txd_o),
      .gpio_i(gpio_in), .gpio_o(gpio_out), .gpio_oe_o(gpio_oe), .test_o(test_result)
  );

endmodule
