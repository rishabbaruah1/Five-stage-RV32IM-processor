// System tests: runs compiled firmware on the complete SoC (suite S-SOC).
//
// +image=<path without extension> selects the program. It is placed directly in
// RAM, except in the loader tests, which send it over the serial line.
//
// Case "run" is for programs from fw/tests. They check themselves and report
// through the TEST register. In the other cases the testbench plays the role of
// the outside world and checks what it sees on the pins.
//
// With NETLIST defined, the design is the output of synthesis (scripts/gate_sim.py).
// Internal signals then have flat names, and only registers are sure to exist.
module soc_tb #(
    parameter logic [31:0] CLK_HZ = 32'd50_000_000
);
  import tb_pkg::*;

  // The simulated clock always has this period. With a lower CLK_HZ, simulated
  // time is scaled: one real second is CLK_HZ cycles.
  localparam time CLK_PERIOD = 20ns;
  localparam time SECOND = CLK_PERIOD * CLK_HZ;
  localparam time BIT_TIME = SECOND / 115_200;
  localparam time MILLISECOND = SECOND / 1000;

  localparam logic [31:0] TEST_PASSED = 32'd1;
  localparam logic [4:0] PIN_BOOT_LOADER = 15;
  localparam logic [4:0] PIN_BUTTON_UP = 16;
  localparam logic [4:0] PIN_BUTTON_DOWN = 19;

  logic        clk, rst, rxd, txd;
  logic [31:0] pins, pins_external, gpio_out, gpio_oe, test_result;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

`ifdef EXTERNAL_ARRAYS
  import soc_pkg::*;
  logic                  ram_a_en, ram_b_en, ram_b_we, rom_a_en, rom_b_en;
  logic [RAM_ADDR_W-1:0] ram_a_addr, ram_b_addr;
  logic [ROM_ADDR_W-1:0] rom_a_addr, rom_b_addr;
  logic [3:0]            ram_b_be;
  logic [31:0]           ram_a_rdata, ram_b_rdata, ram_b_wdata, rom_a_rdata, rom_b_rdata;
  ram #(.ADDR_W(RAM_ADDR_W), .INIT_FILE("")) u_ram (
      .clk_i(clk), .a_en_i(ram_a_en), .a_addr_i(ram_a_addr), .a_rdata_o(ram_a_rdata),
      .b_en_i(ram_b_en), .b_we_i(ram_b_we), .b_be_i(ram_b_be), .b_addr_i(ram_b_addr),
      .b_wdata_i(ram_b_wdata), .b_rdata_o(ram_b_rdata)
  );

  rom #(.ADDR_W(ROM_ADDR_W), .INIT_FILE("build/fw/boot/boot.hex")) u_rom (
      .clk_i(clk), .a_en_i(rom_a_en), .a_addr_i(rom_a_addr), .a_rdata_o(rom_a_rdata),
      .b_en_i(rom_b_en), .b_addr_i(rom_b_addr), .b_rdata_o(rom_b_rdata)
  );
`endif

  soc_top
`ifndef NETLIST
      #(.CLK_HZ(CLK_HZ), .ROM_INIT("build/fw/boot/boot.hex"))
`endif
  dut (
`ifdef EXTERNAL_ARRAYS
      .ram_a_en, .ram_b_en, .ram_b_we, .ram_b_be, .ram_a_addr, .ram_b_addr,
      .ram_b_wdata, .ram_a_rdata, .ram_b_rdata, .rom_a_en, .rom_b_en,
      .rom_a_addr, .rom_b_addr, .rom_a_rdata, .rom_b_rdata,
`endif
      .clk_i(clk), .rst_i(rst), .uart_rxd_i(rxd), .uart_txd_o(txd), .gpio_i(pins),
      .gpio_o(gpio_out), .gpio_oe_o(gpio_oe), .test_o(test_result)
  );

  // Pins behave like FPGA pads: a driven pin also reads back its own output.
  assign pins = (gpio_out & gpio_oe) | (pins_external & ~gpio_oe);

  // ---- Bus rules, checked while all programs run -----------------------------------

`ifndef NETLIST
  assert property (@(posedge clk) disable iff (rst) dut.dmem_req && !dut.dmem_ready |=>
                   dut.dmem_req && $stable({dut.dmem_we, dut.dmem_be, dut.dmem_addr}) &&
                   (!dut.dmem_we || $stable(dut.dmem_wdata)))
      else report_error("a data request changed before its reply");
  assert property (@(posedge clk) disable iff (rst) $onehot0(dut.psel))
      else report_error("two peripherals are selected");
  assert property (@(posedge clk) disable iff (rst) (dut.psel != 0) && !dut.penable |=>
                   $stable({dut.psel, dut.pwrite, dut.paddr, dut.pwdata}) && dut.penable)
      else report_error("an APB transfer has no access phase");
`endif

  // ---- Serial line -----------------------------------------------------------

  uart_model peer (.line_o(rxd), .line_i(txd));

  byte unsigned received[$];

  initial begin
    logic [7:0] data;
    logic       valid;
    @(negedge rst);
    forever begin
      peer.receive(data, valid, BIT_TIME);
      if (rst) continue;  // a reset may cut a frame short
      if (!valid) report_error("framing error on the SoC's serial output");
      received.push_back(data);
      $write("%c", data);
    end
  end

  task automatic send_text(input string text);
    foreach (text[i]) peer.send(text[i], BIT_TIME);
  endtask

  task automatic send_word(input logic [31:0] word);
    for (int i = 0; i < 4; i++) peer.send(word[8*i+:8], BIT_TIME);
  endtask

  // Waits for as many characters as the text has, and compares them.
  task automatic expect_text(input string text);
    string got;
    got = "";
    foreach (text[i]) begin
      wait (received.size() != 0);
      got = {got, string'(received.pop_front())};
    end
    count_check();
    if (got != text) report_error($sformatf("serial output \"%s\", want \"%s\"", got, text));
  endtask

  // Skips output up to and including the text.
  task automatic wait_for_text(input string text);
    string got;
    got = "";
    while (got != text) begin
      wait (received.size() != 0);
      got = {got, string'(received.pop_front())};
      if (got.len() > text.len()) got = got.substr(1, got.len() - 1);
    end
    count_check();
  endtask

  // ---- Firmware that checks itself ---------------------------------------------

  task automatic test_run();
    wait (test_result != 0);
    if (test_result != TEST_PASSED) begin
      report_error($sformatf("check in line %0d failed", test_result >> 1));
    end
`ifdef NETLIST
    repeat (dut.\u_sysinfo.scratch ) count_check();
`else
    repeat (dut.u_sysinfo.scratch) count_check();
`endif
  endtask

  // ---- Applications ------------------------------------------------------------

  task automatic test_hello();
    expect_text($sformatf("Hello from RV32I\015\nClock: %0d Hz\015\n", CLK_HZ));
  endtask

  // Sends 300 random bytes without a pause, more than any buffer holds.
  task automatic test_echo();
    byte unsigned data[300];
    foreach (data[i]) data[i] = 8'($urandom);
    expect_text("Echo\015\n");
    fork
      foreach (data[i]) peer.send(data[i], BIT_TIME);
      foreach (data[i]) begin
        wait (received.size() != 0);
        check_eq("echoed byte", 32'(received.pop_front()), 32'(data[i]));
      end
    join
    expect_text("\015\nechoed=300 dropped=0 uart_errors=00000000\015\n");
  endtask

  task automatic test_monitor();
    wait_for_text("> ");
    send_text("w 80008000 deadbeef\015");
    expect_text("w 80008000 deadbeef\015\n> ");
    send_text("w 80008004 12345678\015");
    expect_text("w 80008004 12345678\015\n> ");
    send_text("r 80008000 2\015");
    expect_text("r 80008000 2\015\n80008000: deadbeef 12345678\015\n> ");
    send_text("r 0\015");
    expect_text("r 0\015\nfault cause=5 address=00000000\015\n> ");
    send_text("w 1000 1\015");
    expect_text("w 1000 1\015\nfault cause=7 address=00001000\015\n> ");
    send_text("r 1000300x\0100\015");  // corrects the x with a backspace
    wait_for_text("52563332\015\n> ");
    send_text("w 5\015");
    expect_text("w 5\015\nusage: w ADDRESS VALUE\015\n> ");
    send_text("w 10001004 a5\015");
    expect_text("w 10001004 a5\015\n> ");
    check_eq("LEDs", gpio_out & gpio_oe, 32'h0000_00A5);
  endtask

  // Bounces a button for 8 ms, then holds it.
  task automatic move_button(input logic [4:0] pin, input logic pressed);
    repeat (8) begin
      pins_external[pin] = ~pins_external[pin];
      wait_for(MILLISECOND);
    end
    pins_external[pin] = pressed;
    wait_for(50 * MILLISECOND);
  endtask

  task automatic test_buttons();
    expect_text("Press a button\015\n");
    wait_for(50 * MILLISECOND);
    check_eq("nothing reported at rest", received.size(), 0);
    move_button(PIN_BUTTON_UP, 1'b1);
    expect_text("up pressed\015\n");
    check_eq("LED for the held button", gpio_out, 32'h1000_0000);
    move_button(PIN_BUTTON_DOWN, 1'b1);
    expect_text("down pressed\015\n");
    check_eq("LEDs for both buttons", gpio_out, 32'h9000_0000);
    move_button(PIN_BUTTON_UP, 1'b0);
    expect_text("up released\015\n");
    move_button(PIN_BUTTON_DOWN, 1'b0);
    expect_text("down released\015\n");
    check_eq("each change was reported once", received.size(), 0);
    check_eq("LEDs off", gpio_out, 0);
  endtask

  // The LED count must advance every 125 ms, within 0.1 ms.
  task automatic test_blink();
    time last;
    time step;
    @(gpio_out);
    last = $time;
    for (int unsigned i = 2; i <= 10; i++) begin
      @(gpio_out);
      step = $time - last;
      last = $time;
      check_eq("LED count", gpio_out, i);
      check_eq("LED pins are outputs", gpio_oe, 32'hF000_00FF);
      check_eq("step within tolerance", 32'(step > 125 * MILLISECOND - MILLISECOND / 10 &&
                                            step < 125 * MILLISECOND + MILLISECOND / 10), 1);
    end
  endtask

  task automatic test_crash();
    string text;
    text = "before\015\nException: mcause=00000007 mepc=8000";
    expect_text(text);
    repeat (4) begin
      wait (received.size() != 0);
      void'(received.pop_front());
    end
    expect_text(" mtval=00002000\015\n");
    wait_for(5 * MILLISECOND);
    check_eq("the program did not continue", received.size(), 0);
    check_eq("failure is visible in TEST", test_result, 32'hFFFF_FFFF);
  endtask

  task automatic test_selftest();
    expect_text("Self-test\015\npass memory\015\npass registers\015\npass uart loopback\015\n");
    expect_text("pass timer\015\npass exceptions\015\nSelf-test passed\015\n");
    wait (test_result != 0);
    check_eq("result", test_result, TEST_PASSED);
    check_eq("finished LED only", gpio_out, 32'h8000_0000);
  endtask

  // ---- Boot loader ---------------------------------------------------------------

  localparam int unsigned IMAGE_LIMIT_WORDS = 14 * 1024;
  localparam logic [31:0] IMAGE_BASE = 32'h8000_2000;

  logic [31:0] image_words[IMAGE_LIMIT_WORDS];
  int unsigned image_bytes;

  function automatic logic [31:0] crc32_word(input logic [31:0] crc, input logic [31:0] word);
    logic [31:0] next;
    next = crc ^ word;
    repeat (32) next = (next >> 1) ^ (next[0] ? 32'hEDB8_8320 : 32'h0);
    return next;
  endfunction

  task automatic send_frame(input logic [31:0] length, input logic [31:0] entry,
                            input int unsigned payload_words, input logic [31:0] crc_error);
    logic [31:0] crc;
    crc = crc32_word(crc32_word(32'hFFFF_FFFF, length), entry);
    send_text("RV32");
    send_word(length);
    send_word(entry);
    for (int unsigned i = 0; i < payload_words; i++) begin
      send_word(image_words[i]);
      crc = crc32_word(crc, image_words[i]);
    end
    send_word(~crc ^ crc_error);
  endtask

  task automatic send_image();
    send_frame(image_bytes, IMAGE_BASE, image_bytes / 4, 32'h0);
  endtask

  task automatic test_loader();
    expect_text("rv32-soc loader\015\n");
    send_text("noise RV3");
    send_image();
    expect_text("K");
    test_hello();
  endtask

  // Every kind of bad frame is refused, and a good one still works afterwards.
  task automatic test_loader_errors();
    expect_text("rv32-soc loader\015\n");
    send_frame(image_bytes, IMAGE_BASE, image_bytes / 4, 32'h0000_0100);
    expect_text("C");
    send_frame(32'd0, IMAGE_BASE, 0, 32'h0);
    expect_text("L");
    send_frame(32'd6, IMAGE_BASE, 0, 32'h0);
    expect_text("L");
    send_frame(32'h0000_E004, IMAGE_BASE, 0, 32'h0);  // one word too long for the RAM
    expect_text("L");
    send_frame(32'd8, IMAGE_BASE + 32'd8, 2, 32'h0);  // entry behind the program
    expect_text("L");
    send_frame(32'd8, 32'h8000_0000, 2, 32'h0);  // entry inside the stack
    expect_text("L");
    send_text("RV32");
    send_word(image_bytes);
    send_word(IMAGE_BASE);
    send_word(image_words[0]);  // then silence
    wait_for(400 * MILLISECOND);
    check_eq("still waiting before the timeout", received.size(), 0);
    expect_text("T");
    send_image();
    expect_text("K");
    test_hello();
  endtask

  // The loaded program starts again from its original data after every reset.
  task automatic test_reset();
    repeat (20) begin
      wait_for(time'($urandom_range(32'(30 * MILLISECOND), 100)));
      rst = 1'b1;
      wait_for(10 * BIT_TIME);  // let the serial receiver finish a cut-off frame
      received.delete();
      @(negedge clk) rst = 1'b0;
      expect_text("\015\nrv32-soc monitor, h for help\015\n> ");
    end
  endtask

  // ---- Control ---------------------------------------------------------------------

  string case_name, image;
  int    file;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    if (!$value$plusargs("image=%s", image)) $fatal(1, "missing +image=<program>");
    require_file({image, ".bin"});
    require_file("build/fw/boot/boot.hex");
    pins_external = '0;
    if (case_name inside {"loader", "loader_errors"}) begin
      pins_external[PIN_BOOT_LOADER] = 1'b1;
      file = $fopen({image, ".bin"}, "rb");
      image_bytes = $fread(image_words, file);
      // $fread fills each word from its highest byte; the processor is little-endian.
      foreach (image_words[i]) image_words[i] = {<<8{image_words[i]}};
      $fclose(file);
    end else begin
`ifdef EXTERNAL_ARRAYS
      #1 $readmemh({image, ".hex"}, u_ram.mem);
`else
      #1 $readmemh({image, ".hex"}, dut.u_ram.mem);
`endif
    end
    rst = 1'b1;
    repeat (3) @(negedge clk);
    rst = 1'b0;
    case (case_name)
      "run":           test_run();
      "hello":         test_hello();
      "echo":          test_echo();
      "monitor":       test_monitor();
      "buttons":       test_buttons();
      "blink":         test_blink();
      "crash":         test_crash();
      "selftest":      test_selftest();
      "loader":        test_loader();
      "loader_errors": test_loader_errors();
      "reset":         test_reset();
      default:         $fatal(1, "unknown +case=%s", case_name);
    endcase
`ifdef NETLIST
    $display("\nRan %0d instructions in %0d cycles", dut.\u_core.u_csr.minstret ,
             dut.\u_core.u_csr.mcycle );
`else
    $display("\nRan %0d instructions in %0d cycles", dut.u_core.u_csr.minstret,
             dut.u_core.u_csr.mcycle);
`endif
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
