// Two-flop synchronizer for asynchronous inputs.
//
// If the first flop goes metastable, it has a full clock period to settle before
// the second one samples it. ASYNC_REG makes Vivado place both flops together
// and recognize the crossing. The bits are independent: use it for unrelated
// signals, not for a multi-bit value that must stay consistent.
module synchronizer #(
    parameter int unsigned WIDTH = 1,
    parameter logic [WIDTH-1:0] RESET_VALUE = '0
) (
    input  logic             clk_i,
    input  logic             rst_i,
    input  logic [WIDTH-1:0] async_i,
    output logic [WIDTH-1:0] sync_o
);

  (* ASYNC_REG = "TRUE" *) logic [WIDTH-1:0] stage1, stage2;

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      stage1 <= RESET_VALUE;
      stage2 <= RESET_VALUE;
    end else begin
      stage1 <= async_i;
      stage2 <= stage1;
    end
  end

  assign sync_o = stage2;

endmodule
