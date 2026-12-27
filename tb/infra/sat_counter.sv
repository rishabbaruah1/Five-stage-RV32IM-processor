// Saturating up-counter used only to test the test infrastructure.
// It is not part of the SoC, and its tests do not count toward AC-3.
//
// INJECT_FAULT = 1 removes the saturation, so the counter wraps to zero. The
// test runner must report that build as a failure.
module sat_counter #(
    parameter int unsigned WIDTH = 4,
    parameter bit INJECT_FAULT = 1'b0
) (
    input  logic             clk_i,
    input  logic             rst_i,
    input  logic             en_i,
    output logic [WIDTH-1:0] count_o
);

  logic at_max;
  assign at_max = &count_o;

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      count_o <= '0;
    end else if (en_i && (!at_max || INJECT_FAULT)) begin
      count_o <= count_o + 1'b1;
    end
  end

endmodule
