// Unit tests for the reset synchronizer and the input synchronizer (suite U-RST).
//
// Simulation cannot show metastability. These tests check the structure's logic:
// immediate assertion, clocked release, fixed delay, and no direct path from an
// asynchronous input to the output.
module reset_tb;
  import tb_pkg::*;

  localparam time CLK_PERIOD = 20ns;

  logic       clk, clk_enable, async_rst, rst_out, rst;
  logic [3:0] async_in, sync_out;

  initial begin
    clk = 1'b0;
    forever begin
      #(CLK_PERIOD / 2);
      clk = clk_enable ? ~clk : 1'b0;
    end
  end

  reset_sync dut_reset (.clk_i(clk), .async_rst_i(async_rst), .rst_o(rst_out));

  synchronizer #(.WIDTH(4), .RESET_VALUE(4'b1010)) dut_sync (
      .clk_i(clk), .rst_i(rst), .async_i(async_in), .sync_o(sync_out)
  );

  // The clock is stopped, as it is before the clock generator has locked.
  task automatic test_assert_without_clock();
    async_rst = 1'b0;
    repeat (4) @(posedge clk);
    #1 check_eq("released", 32'(rst_out), 0);
    clk_enable = 1'b0;
    #50;
    async_rst = 1'b1;
    #1 check_eq("asserted without a clock edge", 32'(rst_out), 1);
  endtask

  task automatic test_release();
    async_rst = 1'b1;
    repeat (3) @(posedge clk);
    #3 async_rst = 1'b0;
    #1 check_eq("still asserted before an edge", 32'(rst_out), 1);
    @(posedge clk);
    #1 check_eq("still asserted after one edge", 32'(rst_out), 1);
    @(posedge clk);
    #1 check_eq("released after two edges", 32'(rst_out), 0);
  endtask

  // Releases at 100 random phases; the output may change only at a clock edge.
  task automatic test_release_phase();
    repeat (100) begin
      async_rst = 1'b1;
      @(posedge clk);
      wait_for(time'($urandom_range(18, 1)));
      async_rst = 1'b0;
      @(negedge rst_out);
      check_eq("released at a rising clock edge", 32'($time % CLK_PERIOD), 32'(CLK_PERIOD / 2));
    end
  endtask

  task automatic test_short_pulse();
    async_rst = 1'b0;
    repeat (4) @(posedge clk);
    #3 async_rst = 1'b1;
    #2 async_rst = 1'b0;
    #1 check_eq("a 2 ns pulse asserts reset", 32'(rst_out), 1);
    @(posedge clk);
    #1 check_eq("and holds it past the next edge", 32'(rst_out), 1);
    @(posedge clk);
    #1 check_eq("then releases it", 32'(rst_out), 0);
  endtask

  task automatic test_sync_delay();
    check_eq("reset value", 32'(sync_out), 32'(4'b1010));
    rst = 1'b0;  // async_in is zero
    repeat (2) @(posedge clk);
    for (int unsigned i = 0; i < 16; i++) begin
      @(negedge clk);
      async_in = 4'(i);
      @(posedge clk);
      #1 check_eq("unchanged after one edge", 32'(sync_out), (i == 0) ? 0 : i - 1);
      @(posedge clk);
      #1 check_eq("visible after two edges", 32'(sync_out), i);
    end
  endtask

  // The output must equal the input as it was two clock edges earlier, whatever
  // the phase of the input changes.
  task automatic test_sync_phase();
    logic [3:0] sampled, previous;
    rst      = 1'b0;
    async_in = '0;
    repeat (3) @(posedge clk);
    previous = '0;
    repeat (200) begin
      wait_for(time'($urandom_range(18, 1)));
      async_in = 4'($urandom);
      #1 check_eq("no direct path to the output", 32'(sync_out), 32'(previous));
      sampled = async_in;
      @(posedge clk);
      #1 previous = sync_out;
      @(posedge clk);
      #1 check_eq("two edges later", 32'(sync_out), 32'(sampled));
      previous = sync_out;
    end
  endtask

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    clk_enable = 1'b1;
    async_rst  = 1'b1;
    rst        = 1'b1;
    async_in   = '0;
    repeat (3) @(posedge clk);
    #1;
    case (case_name)
      "assert_without_clock": test_assert_without_clock();
      "release":              test_release();
      "release_phase":        test_release_phase();
      "short_pulse":          test_short_pulse();
      "sync_delay":           test_sync_delay();
      "sync_phase":           test_sync_phase();
      default:                $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
