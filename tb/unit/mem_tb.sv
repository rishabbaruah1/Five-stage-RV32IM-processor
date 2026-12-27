// Unit tests for the RAM and the boot ROM (suite U-MEM).
module mem_tb;
  import tb_pkg::*;

  localparam time CLK_PERIOD = 20ns;
  localparam int unsigned ADDR_W = 6;
  localparam int unsigned WORDS = 1 << ADDR_W;

  logic              clk;
  logic              a_en, b_en, b_we;
  logic [3:0]        b_be;
  logic [ADDR_W-1:0] a_addr, b_addr;
  logic [31:0]       b_wdata, a_rdata, b_rdata, rom_a_rdata, rom_b_rdata;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  ram #(.ADDR_W(ADDR_W), .INIT_FILE("tb/unit/mem_init.hex")) dut_ram (
      .clk_i(clk), .a_en_i(a_en), .a_addr_i(a_addr), .a_rdata_o(a_rdata), .b_en_i(b_en),
      .b_we_i(b_we), .b_be_i(b_be), .b_addr_i(b_addr), .b_wdata_i(b_wdata), .b_rdata_o(b_rdata)
  );

  rom #(.ADDR_W(ADDR_W), .INIT_FILE("tb/unit/mem_init.hex")) dut_rom (
      .clk_i(clk), .a_en_i(a_en), .a_addr_i(a_addr), .a_rdata_o(rom_a_rdata), .b_en_i(b_en),
      .b_addr_i(b_addr), .b_rdata_o(rom_b_rdata)
  );

  function automatic logic [ADDR_W-1:0] word(input int unsigned addr);
    if (addr >= WORDS) $fatal(1, "testbench used word %0d", addr);
    return ADDR_W'(addr);
  endfunction

  task automatic write(input int unsigned addr, input logic [31:0] data, input logic [3:0] be);
    b_en    = 1'b1;
    b_we    = 1'b1;
    b_be    = be;
    b_addr  = word(addr);
    b_wdata = data;
    @(negedge clk);
    b_en = 1'b0;
    b_we = 1'b0;
  endtask

  task automatic read_b(input int unsigned addr);
    b_en   = 1'b1;
    b_we   = 1'b0;
    b_addr = word(addr);
    @(negedge clk);
    b_en = 1'b0;
  endtask

  task automatic read_a(input int unsigned addr);
    a_en   = 1'b1;
    a_addr = word(addr);
    @(negedge clk);
    a_en = 1'b0;
  endtask

  task automatic test_data_port();
    for (int unsigned i = 0; i < WORDS; i++) write(i, 32'hC0DE_0000 + i, 4'hF);
    for (int unsigned i = 0; i < WORDS; i++) begin
      read_b(i);
      check_eq($sformatf("word %0d", i), b_rdata, 32'hC0DE_0000 + i);
    end
  endtask

  task automatic test_byte_enables();
    logic [31:0] want;
    for (int unsigned be = 0; be < 16; be++) begin
      write(5, 32'h1122_3344, 4'hF);
      write(5, 32'hAABB_CCDD, 4'(be));
      want = 32'h1122_3344;
      for (int i = 0; i < 4; i++) if (be[i]) want[8*i+:8] = 8'(32'hAABB_CCDD >> (8 * i));
      read_b(5);
      check_eq($sformatf("byte enables 0x%0x", be), b_rdata, want);
    end
  endtask

  task automatic test_fetch_port();
    for (int unsigned i = 0; i < WORDS; i++) write(i, ~i, 4'hF);
    for (int unsigned i = 0; i < WORDS; i++) begin
      read_a(i);
      check_eq($sformatf("fetch of word %0d", i), a_rdata, ~i);
    end
  endtask

  // Both ports use one address in the cycle in which it is written.
  task automatic test_collision();
    write(9, 32'h0000_01D0, 4'hF);
    a_en   = 1'b1;
    a_addr = ADDR_W'(9);
    write(9, 32'h0000_0E30, 4'hF);
    check_eq("fetch port sees the old value", a_rdata, 32'h0000_01D0);
    check_eq("data port sees the old value", b_rdata, 32'h0000_01D0);
    @(negedge clk);
    a_en = 1'b0;
    check_eq("fetch port sees the new value next", a_rdata, 32'h0000_0E30);
  endtask

  task automatic test_hold();
    write(1, 32'h1111_1111, 4'hF);
    write(2, 32'h2222_2222, 4'hF);
    read_a(1);
    read_b(1);
    a_addr = ADDR_W'(2);
    b_addr = ADDR_W'(2);
    repeat (3) begin
      @(negedge clk);
      check_eq("fetch port holds while disabled", a_rdata, 32'h1111_1111);
      check_eq("data port holds while disabled", b_rdata, 32'h1111_1111);
    end
  endtask

  // Random writes and reads on both ports against an array model.
  task automatic test_random();
    logic [31:0] model[WORDS];
    logic [31:0] want_a, want_b;
    for (int unsigned i = 0; i < WORDS; i++) begin
      model[i] = $urandom;
      write(i, model[i], 4'hF);
    end
    a_en = 1'b1;
    b_en = 1'b1;
    repeat (500) begin
      a_addr  = ADDR_W'($urandom);
      b_addr  = ADDR_W'($urandom);
      b_we    = 1'($urandom);
      b_be    = 4'($urandom);
      b_wdata = $urandom;
      want_a  = model[a_addr];
      want_b  = model[b_addr];
      for (int i = 0; i < 4; i++) if (b_we && b_be[i]) model[b_addr][8*i+:8] = b_wdata[8*i+:8];
      @(negedge clk);
      check_eq("fetch port", a_rdata, want_a);
      check_eq("data port", b_rdata, want_b);
    end
  endtask

  logic [31:0] init_words[4] = '{32'h11223344, 32'h55667788, 32'h99AABBCC, 32'hDDEEFF00};

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    {a_en, b_en, b_we, b_be} = '0;
    a_addr  = '0;
    b_addr  = '0;
    b_wdata = '0;
    @(negedge clk);
    case (case_name)
      "data_port":    test_data_port();
      "byte_enables": test_byte_enables();
      "fetch_port":   test_fetch_port();
      "collision":    test_collision();
      "hold":         test_hold();
      "random":       test_random();
      "ram_init":
        foreach (init_words[i]) begin
          read_a(i);
          check_eq("initial RAM contents", a_rdata, init_words[i]);
        end
      "rom":
        foreach (init_words[i]) begin
          b_en   = 1'b1;
          b_addr = ADDR_W'(3 - i);
          read_a(i);
          check_eq("ROM fetch port", rom_a_rdata, init_words[i]);
          check_eq("ROM data port", rom_b_rdata, init_words[3-i]);
        end
      default:        $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
