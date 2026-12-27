// Example testbench: one bench, several cases chosen with +case=<name>.
// Later unit testbenches follow the same structure.
module sat_counter_tb;
  import tb_pkg::*;

  parameter bit INJECT_FAULT = 1'b0;

  localparam int unsigned WIDTH = 4;
  localparam int unsigned MAX_COUNT = (1 << WIDTH) - 1;
  localparam time CLK_PERIOD = 20ns;  // 50 MHz

  logic             clk;
  logic             rst = 1'b1;
  logic             en = 1'b0;
  logic [WIDTH-1:0] count;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  sat_counter #(
      .WIDTH(WIDTH),
      .INJECT_FAULT(INJECT_FAULT)
  ) dut (
      .clk_i(clk),
      .rst_i(rst),
      .en_i(en),
      .count_o(count)
  );

  // Inputs change on the falling edge, half a period away from the sampling
  // edge, so results do not depend on simulator event order.
  task automatic step(input logic rst_value, input logic en_value);
    rst = rst_value;
    en  = en_value;
    @(negedge clk);
  endtask

  task automatic test_reset();
    step(1'b1, 1'b0);
    check_eq("count after power-up reset", 32'(count), 0);
    repeat (3) step(1'b0, 1'b1);
    step(1'b1, 1'b1);
    check_eq("reset wins over enable", 32'(count), 0);
  endtask

  task automatic test_saturate();
    step(1'b1, 1'b0);
    for (int unsigned i = 1; i <= MAX_COUNT + 3; i++) begin
      step(1'b0, 1'b1);
      check_eq("count while enabled", 32'(count), (i < MAX_COUNT) ? i : MAX_COUNT);
    end
  endtask

  // Random enables checked against a model that is written differently from the
  // design: it counts in an int and clamps, instead of comparing all bits.
  task automatic test_random_enable();
    int unsigned model = 0;
    logic        random_en;
    step(1'b1, 1'b0);
    repeat (200) begin
      random_en = 1'($urandom_range(1));
      step(1'b0, random_en);
      model += 32'(random_en);
      if (model > MAX_COUNT) model = MAX_COUNT;
      check_eq("count against model", 32'(count), model);
    end
  endtask

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    @(negedge clk);
    case (case_name)
      "reset":         test_reset();
      "saturate":      test_saturate();
      "random_enable": test_random_enable();
      default:         $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
