// A simulated board for interactive use and for testing scripts/board.py
// (make sim-board). It is not a test.
//
// With the default clock, 27 times slower than on the real board, the simulation
// runs at close to real time. That is enough for typing, but the firmware is then
// too slow to echo a continuous stream or to keep 100 microsecond deadlines.
module sim_board #(
    parameter logic [31:0] CLK_HZ = 32'd1_843_200  // 16 clocks per bit at 115,200 baud
);

  localparam time CLK_PERIOD = 20ns;
  localparam time BIT_TIME = CLK_PERIOD * CLK_HZ / 115_200;
  localparam int unsigned CLKS_PER_MS = CLK_HZ / 1000;

  import "DPI-C" function int serial_open();
  import "DPI-C" function int serial_read();
  import "DPI-C" function void serial_write(input int value);
  import "DPI-C" function void serial_pace(input int milliseconds);

  logic        clk, rst, rxd, txd;
  logic [31:0] gpio_out, gpio_oe, test_result;
  logic [31:0] pins;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  soc_top #(.CLK_HZ(CLK_HZ), .ROM_INIT("build/fw/boot/boot.hex")) dut (
      .clk_i(clk), .rst_i(rst), .uart_rxd_i(rxd), .uart_txd_o(txd), .gpio_i(pins),
      .gpio_o(gpio_out), .gpio_oe_o(gpio_oe), .test_o(test_result)
  );

  uart_model peer (.line_o(rxd), .line_i(txd));

  logic unused;
  assign unused = &{1'b0, gpio_oe, test_result};

  initial begin
    logic [7:0] data;
    logic       valid;
    forever begin
      peer.receive(data, valid, BIT_TIME);
      if (valid) serial_write(32'(data));
    end
  end

  int value;
  initial begin
    forever begin
      tb_pkg::wait_for(BIT_TIME);
      value = serial_read();
      if (value >= 0) peer.send(value[7:0], BIT_TIME);
    end
  end

  always @(gpio_out) $display("LEDs: %b %b", gpio_out[31:28], gpio_out[7:0]);

  int milliseconds;
  string image;
  initial begin
    if (serial_open() != 0) $fatal(1, "no serial port");
    pins = $test$plusargs("loader") ? 32'h0000_8000 : 32'h0;  // switch 7
    if ($value$plusargs("image=%s", image)) #1 $readmemh(image, dut.u_ram.mem);
    rst = 1'b1;
    repeat (3) @(negedge clk);
    rst = 1'b0;
    for (milliseconds = 1; ; milliseconds++) begin
      repeat (CLKS_PER_MS) @(posedge clk);
      serial_pace(milliseconds);
    end
  end

endmodule
