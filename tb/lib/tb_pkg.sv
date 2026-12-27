// Shared self-checking helpers for every testbench.
//
// A testbench compares values with check_eq() and ends with finish_test(),
// which prints one verdict line. scripts/run_tests.py accepts a test only if it
// finds that line, so a simulation that stops early is never taken for a pass.
package tb_pkg;

  int unsigned checks = 0;
  int unsigned errors = 0;

  function automatic void check_eq(input string what, input logic [31:0] got,
                                   input logic [31:0] want);
    checks++;
    if (got !== want) begin
      errors++;
      $display("MISMATCH at %0d ns: %s: got 0x%08x, want 0x%08x", $time, what, got, want);
    end
  endfunction

  // Records every signal when the runner asks for it (make wave).
  function automatic void start_wave();
    string path;
    if ($value$plusargs("wave=%s", path)) begin
      $dumpfile(path);
      $dumpvars;
    end
  endfunction

  // +id=<test id> only labels the verdict, so that a saved log names its test.
  task automatic finish_test(input int unsigned cycles);
    string id;
    if (!$value$plusargs("id=%s", id)) id = "unknown";
    $display("TB_RESULT id=%s verdict=%s checks=%0d errors=%0d cycles=%0d", id,
             (errors == 0) ? "PASS" : "FAIL", checks, errors, cycles);
    $finish;
  endtask

endpackage
