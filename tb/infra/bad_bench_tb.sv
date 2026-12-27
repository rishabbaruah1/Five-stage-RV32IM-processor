// Testbench mistakes that the runner must not report as passes.
// Used only through tb/infra/fault_tests.json.
module bad_bench_tb;
  import tb_pkg::*;

  logic clk;
  initial begin
    clk = 1'b0;
    forever #10ns clk = ~clk;
  end

  logic req = 1'b0;
  logic en_assert = 1'b0;
  assert property (@(posedge clk) disable iff (!en_assert) !req)
  else $error("req must stay low");

  string case_name;
  initial begin
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    @(negedge clk);
    case (case_name)
      "hang":       forever @(negedge clk);
      "no_verdict": $finish;
      "no_checks":  finish_test(1);
      "assertion": begin
        en_assert = 1'b1;
        req = 1'b1;
        repeat (2) @(negedge clk);
        check_eq("comparison that passes", 1, 1);
        finish_test(3);
      end
      default: $fatal(1, "unknown +case=%s", case_name);
    endcase
  end

endmodule
