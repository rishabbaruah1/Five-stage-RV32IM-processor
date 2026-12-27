// Unit tests for the UART (suite U-UART).
module uart_tb;
  import tb_pkg::*;

  localparam time CLK_PERIOD = 20ns;
  localparam logic [15:0] DATA = 16'h00;
  localparam logic [15:0] STATUS = 16'h04;
  localparam logic [15:0] CTRL = 16'h08;
  localparam logic [15:0] BAUDDIV = 16'h0C;

  // STATUS and CTRL bits
  localparam logic [31:0] RX_READY = 32'h01, TX_EMPTY = 32'h02, TX_FULL = 32'h04, TX_IDLE = 32'h08;
  localparam logic [31:0] OVERRUN = 32'h10, FRAME_ERROR = 32'h20, TX_OVERFLOW = 32'h40;
  localparam logic [31:0] TX_EN = 32'h01, RX_EN = 32'h02, RX_IE = 32'h04, TX_IE = 32'h08;
  localparam logic [31:0] LOOPBACK = 32'h10;
  localparam logic [31:0] NO_DATA = 32'h8000_0000;

  // Most tests run at the fastest rate, 16 clocks per bit, to keep them short.
  localparam int unsigned FAST_DIV = 16;
  localparam time FAST_BIT = FAST_DIV * CLK_PERIOD;
  localparam int unsigned DIV_115200 = 434;
  localparam int unsigned FIFO_DEPTH = 16;

  logic        clk, rst;
  logic        psel, penable, pwrite, pslverr;
  logic [15:0] paddr;
  logic [31:0] pwdata, prdata;
  logic        rxd, txd, irq;
  int unsigned txd_falls;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  apb_driver apb (
      .clk_i(clk), .psel_o(psel), .penable_o(penable), .pwrite_o(pwrite), .paddr_o(paddr),
      .pwdata_o(pwdata), .pslverr_i(pslverr), .prdata_i(prdata)
  );

  uart dut (
      .clk_i(clk), .rst_i(rst), .psel_i(psel), .penable_i(penable), .pwrite_i(pwrite),
      .paddr_i(paddr), .pwdata_i(pwdata), .pslverr_o(pslverr), .prdata_o(prdata),
      .rxd_i(rxd), .txd_o(txd), .irq_o(irq)
  );

  uart_model peer (.line_o(rxd), .line_i(txd));

  initial txd_falls = 0;
  always @(negedge txd) txd_falls <= txd_falls + 1;

  task automatic start_fast(input logic [31:0] control);
    apb.write(BAUDDIV, FAST_DIV);
    apb.write(CTRL, control);
  endtask

  task automatic check_flags(input string what, input logic [31:0] mask, input logic [31:0] want);
    logic [31:0] value;
    apb.read(STATUS, value);
    check_eq(what, value & mask, want);
  endtask

  task automatic expect_byte(input string what, input logic [7:0] want, input time bit_time);
    logic [7:0] data;
    logic       valid;
    peer.receive(data, valid, bit_time);
    check_eq({what, ": framing"}, 32'(valid), 1);
    check_eq(what, 32'(data), 32'(want));
  endtask

  task automatic test_reset();
    apb.check("DATA", DATA, NO_DATA);
    apb.check("STATUS", STATUS, TX_EMPTY | TX_IDLE);
    apb.check("CTRL", CTRL, 0);
    apb.check("BAUDDIV", BAUDDIV, DIV_115200);
    check_eq("line idles high", 32'(txd), 1);
    check_eq("no interrupt", 32'(irq), 0);
  endtask

  task automatic test_registers();
    apb.write(CTRL, 32'hFFFF_FFFC);
    apb.check("CTRL keeps its five bits", CTRL, 32'h0000_001C);
    apb.write(BAUDDIV, 32'hABCD_1234);
    apb.check("BAUDDIV keeps 16 bits", BAUDDIV, 32'h0000_1234);
    apb.write(BAUDDIV, 32'd15);
    apb.check("a divider of 15 is raised to 16", BAUDDIV, 32'd16);
    apb.write(BAUDDIV, 32'd17);
    apb.check("a divider of 17 is accepted", BAUDDIV, 32'd17);
  endtask

  task automatic test_undefined();
    apb.check_undefined(16'h0010);
    apb.check_undefined(16'h0FFC);
  endtask

  // Measures every edge of one frame at 115,200 baud. 0x55 changes on each bit.
  task automatic test_tx_timing();
    time start;
    apb.write(CTRL, TX_EN);
    fork
      apb.write(DATA, 32'h55);
      begin
        @(negedge txd);
        start = $time;
        for (int unsigned i = 1; i < 10; i++) begin
          @(txd);
          check_eq($sformatf("edge %0d in clock cycles", i), 32'(($time - start) / CLK_PERIOD),
                   i * DIV_115200);
        end
      end
    join
  endtask

  task automatic test_tx_values();
    start_fast(TX_EN);
    for (int unsigned i = 0; i < 256; i++) begin
      fork
        apb.write(DATA, i);
        expect_byte("transmitted byte", 8'(i), FAST_BIT);
      join
    end
  endtask

  // A full FIFO must leave as one stream, with a start bit every 10 bit times.
  task automatic test_tx_back_to_back();
    time start;
    apb.write(BAUDDIV, FAST_DIV);
    for (int unsigned i = 0; i < FIFO_DEPTH; i++) apb.write(DATA, 32'hF0 + i);
    fork
      apb.write(CTRL, TX_EN);
      begin
        @(negedge txd);
        start = $time;
        for (int unsigned i = 0; i < FIFO_DEPTH; i++) begin
          expect_byte("byte in order", 8'(32'hF0 + i), FAST_BIT);
          if (i != FIFO_DEPTH - 1) begin
            @(negedge txd);
            check_eq("no gap between frames", 32'(($time - start) / CLK_PERIOD),
                     (i + 1) * 10 * FAST_DIV);
          end
        end
      end
    join
  endtask

  task automatic test_tx_overflow();
    logic [7:0] data;
    logic       valid;
    apb.write(BAUDDIV, FAST_DIV);
    for (int unsigned i = 0; i < FIFO_DEPTH; i++) begin
      check_flags("not full yet", TX_FULL, 0);
      apb.write(DATA, i);
    end
    check_flags("full, no overflow", TX_FULL | TX_OVERFLOW, TX_FULL);
    apb.write(DATA, 32'hEE);
    check_flags("overflow is reported", TX_OVERFLOW, TX_OVERFLOW);
    fork
      apb.write(CTRL, TX_EN);
      for (int unsigned i = 0; i < FIFO_DEPTH; i++) begin
        peer.receive(data, valid, FAST_BIT);
        check_eq("the first 16 bytes are intact", 32'({valid, data}), 32'({1'b1, 8'(i)}));
      end
    join
    #(20 * FAST_BIT);
    check_flags("the extra byte was dropped", TX_IDLE, TX_IDLE);
  endtask

  task automatic test_tx_disabled();
    apb.write(BAUDDIV, FAST_DIV);
    apb.write(DATA, 32'h3C);
    #(20 * FAST_BIT);
    check_eq("line stays idle", 32'(txd), 1);
    check_flags("byte is still queued", TX_EMPTY | TX_IDLE, 0);
    fork
      apb.write(CTRL, TX_EN);
      expect_byte("sent after enabling", 8'h3C, FAST_BIT);
    join
  endtask

  task automatic test_tx_status();
    start_fast(TX_EN);
    check_flags("idle", TX_EMPTY | TX_IDLE, TX_EMPTY | TX_IDLE);
    apb.write(DATA, 32'h00);
    apb.write(DATA, 32'h00);
    check_flags("one byte moving, one queued", TX_EMPTY | TX_IDLE, 0);
    #(12 * FAST_BIT);
    check_flags("FIFO empty, last byte still moving", TX_EMPTY | TX_IDLE, TX_EMPTY);
    #(12 * FAST_BIT);
    check_flags("idle again", TX_EMPTY | TX_IDLE, TX_EMPTY | TX_IDLE);
  endtask

  task automatic test_rx_values();
    start_fast(RX_EN);
    for (int unsigned i = 0; i < 256; i++) begin
      peer.send(8'(i), FAST_BIT);
      apb.check("received byte", DATA, i);
    end
  endtask

  task automatic test_rx_fifo();
    start_fast(RX_EN);
    for (int unsigned i = 0; i < FIFO_DEPTH; i++) peer.send(8'(8'h30 + i), FAST_BIT);
    check_flags("data ready, no overrun", RX_READY | OVERRUN, RX_READY);
    for (int unsigned i = 0; i < FIFO_DEPTH; i++) apb.check("byte in order", DATA, 32'h30 + i);
    check_flags("empty", RX_READY, 0);
  endtask

  task automatic test_rx_empty();
    apb.check("empty FIFO is marked by bit 31", DATA, NO_DATA);
    start_fast(RX_EN);
    peer.send(8'h00, FAST_BIT);
    apb.check("a received zero is not", DATA, 32'h0);
    apb.check("empty again", DATA, NO_DATA);
  endtask

  task automatic test_rx_overrun();
    start_fast(RX_EN);
    for (int unsigned i = 0; i < FIFO_DEPTH + 1; i++) peer.send(8'(i), FAST_BIT);
    check_flags("overrun is reported", OVERRUN, OVERRUN);
    for (int unsigned i = 0; i < FIFO_DEPTH; i++) apb.check("older bytes are kept", DATA, i);
    apb.check("the newest byte was dropped", DATA, NO_DATA);
  endtask

  task automatic test_rx_frame_error();
    start_fast(RX_EN);
    peer.send_frame(8'hA5, 1'b0, FAST_BIT);
    #(2 * FAST_BIT);
    check_flags("framing error, no data", FRAME_ERROR | RX_READY, FRAME_ERROR);
    peer.send(8'h5A, FAST_BIT);
    apb.check("the next frame is received", DATA, 32'h5A);
  endtask

  // A line held low for a long time is one error, not a stream of zeros.
  task automatic test_rx_break();
    start_fast(RX_EN);
    force rxd = 1'b0;
    #(50 * FAST_BIT);
    check_flags("one framing error", FRAME_ERROR | RX_READY, FRAME_ERROR);
    apb.write(STATUS, FRAME_ERROR);
    #(50 * FAST_BIT);
    check_flags("no further errors", FRAME_ERROR | RX_READY, 0);
    release rxd;
    #(2 * FAST_BIT);
    peer.send(8'hC3, FAST_BIT);
    apb.check("reception continues afterwards", DATA, 32'hC3);
  endtask

  task automatic test_rx_glitch();
    start_fast(RX_EN);
    for (int unsigned i = 1; i <= 6; i++) begin
      force rxd = 1'b0;
      repeat (i) @(posedge clk);
      release rxd;
      #(12 * FAST_BIT);
      check_flags($sformatf("%0d-cycle glitch is ignored", i), RX_READY | FRAME_ERROR, 0);
    end
    peer.send(8'h96, FAST_BIT);
    apb.check("a real frame is received", DATA, 32'h96);
  endtask

  // The sender's clock is off by 2% at the real baud rate.
  task automatic test_rx_tolerance(input time bit_time);
    apb.write(CTRL, RX_EN);
    for (int unsigned i = 0; i < 8; i++) begin
      peer.send(8'(8'h55 ^ (i * 8'h25)), bit_time);
      apb.check("received byte", DATA, 32'(8'(8'h55 ^ (i * 8'h25))));
    end
    check_flags("no errors", FRAME_ERROR | OVERRUN, 0);
  endtask

  task automatic test_rx_disabled();
    apb.write(BAUDDIV, FAST_DIV);
    peer.send(8'h77, FAST_BIT);
    check_flags("nothing received while disabled", RX_READY | FRAME_ERROR, 0);
    apb.write(CTRL, RX_EN);
    peer.send(8'h78, FAST_BIT);
    apb.check("received after enabling", DATA, 32'h78);
  endtask

  task automatic test_loopback();
    int unsigned falls_before;
    start_fast(TX_EN | RX_EN | LOOPBACK);
    falls_before = txd_falls;
    apb.write(DATA, 32'hD2);
    apb.write(DATA, 32'h2D);
    #(24 * FAST_BIT);
    check_eq("pin stays idle during loopback", txd_falls, falls_before);
    apb.check("first byte came back", DATA, 32'hD2);
    apb.check("second byte came back", DATA, 32'h2D);
  endtask

  task automatic test_rx_interrupt();
    start_fast(RX_EN);
    peer.send(8'h11, FAST_BIT);
    check_eq("no interrupt while disabled", 32'(irq), 0);
    apb.write(CTRL, RX_EN | RX_IE);
    check_eq("interrupt while data is waiting", 32'(irq), 1);
    peer.send(8'h22, FAST_BIT);
    apb.check("first byte", DATA, 32'h11);
    check_eq("still active with data left", 32'(irq), 1);
    apb.check("second byte", DATA, 32'h22);
    check_eq("ends when the FIFO is empty", 32'(irq), 0);
  endtask

  task automatic test_tx_interrupt();
    apb.write(BAUDDIV, FAST_DIV);
    check_eq("no interrupt while disabled", 32'(irq), 0);
    apb.write(CTRL, TX_IE);
    check_eq("interrupt while the FIFO is empty", 32'(irq), 1);
    apb.write(DATA, 32'h01);
    check_eq("ends when data is queued", 32'(irq), 0);
    apb.write(CTRL, TX_IE | TX_EN);
    #(2 * FAST_BIT);
    check_eq("returns once the byte has left the FIFO", 32'(irq), 1);
  endtask

  task automatic test_flag_clear();
    start_fast(RX_EN);
    peer.send_frame(8'h00, 1'b0, FAST_BIT);
    #(2 * FAST_BIT);
    for (int unsigned i = 0; i < FIFO_DEPTH + 1; i++) peer.send(8'(i), FAST_BIT);
    check_flags("both flags set", FRAME_ERROR | OVERRUN, FRAME_ERROR | OVERRUN);
    apb.write(STATUS, 32'h0);
    check_flags("writing zero clears nothing", FRAME_ERROR | OVERRUN, FRAME_ERROR | OVERRUN);
    apb.write(STATUS, OVERRUN);
    check_flags("only the selected flag is cleared", FRAME_ERROR | OVERRUN, FRAME_ERROR);
    apb.write(STATUS, 32'hFFFF_FFFF);
    check_flags("read-only bits are not affected", 32'h7F, RX_READY | TX_EMPTY | TX_IDLE);
  endtask

  // Both directions at once with random data and random gaps.
  task automatic test_full_duplex();
    logic [7:0]  to_dut[64], from_dut[64];
    logic [7:0]  data;
    logic        valid;
    logic [31:0] value;
    int unsigned received = 0;
    foreach (to_dut[i]) to_dut[i] = 8'($urandom);
    foreach (from_dut[i]) from_dut[i] = 8'($urandom);
    start_fast(TX_EN | RX_EN);
    fork
      foreach (to_dut[i]) begin
        peer.send(to_dut[i], FAST_BIT);
        wait_for(time'($urandom_range(300, 1)));
      end
      for (int unsigned i = 0; i < 64; i++) begin
        peer.receive(data, valid, FAST_BIT);
        check_eq("transmitted byte", 32'({valid, data}), 32'({1'b1, from_dut[i]}));
      end
      begin
        int unsigned sent = 0;
        while (received < 64 || sent < 64) begin
          apb.read(STATUS, value);
          if ((value & RX_READY) != 0) begin
            apb.check("received byte", DATA, 32'(to_dut[received]));
            received++;
          end
          if ((value & TX_FULL) == 0 && sent < 64) begin
            apb.write(DATA, 32'(from_dut[sent]));
            sent++;
          end
        end
      end
    join
    check_flags("no errors", OVERRUN | FRAME_ERROR | TX_OVERFLOW, 0);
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
      "registers":             test_registers();
      "undefined":             test_undefined();
      "tx_timing":             test_tx_timing();
      "tx_values":             test_tx_values();
      "tx_back_to_back":       test_tx_back_to_back();
      "tx_overflow":           test_tx_overflow();
      "tx_disabled":           test_tx_disabled();
      "tx_status":             test_tx_status();
      "rx_values":             test_rx_values();
      "rx_fifo":               test_rx_fifo();
      "rx_empty":              test_rx_empty();
      "rx_overrun":            test_rx_overrun();
      "rx_frame_error":        test_rx_frame_error();
      "rx_break":              test_rx_break();
      "rx_glitch":             test_rx_glitch();
      "rx_fast_sender":        test_rx_tolerance(8506ns);  // 2% short bits
      "rx_slow_sender":        test_rx_tolerance(8854ns);  // 2% long bits
      "rx_disabled":           test_rx_disabled();
      "loopback":              test_loopback();
      "rx_interrupt":          test_rx_interrupt();
      "tx_interrupt":          test_tx_interrupt();
      "flag_clear":            test_flag_clear();
      "full_duplex":           test_full_duplex();
      default:                 $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
