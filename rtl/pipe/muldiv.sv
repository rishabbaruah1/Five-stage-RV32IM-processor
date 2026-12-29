// Multiplication uses one signed 33x33 product. Restoring division consumes
// one dividend bit per clock and holds the result until EX advances.
module muldiv (
    input logic clk_i, rst_i, start_i, consume_i,
    input logic [2:0] op_i,
    input logic [31:0] a_i, b_i,
    output logic done_o,
    output logic [31:0] result_o
);
  logic signed [32:0] lhs, rhs;
  logic signed [65:0] product;
  assign lhs = $signed({(op_i != 3) && a_i[31], a_i});
  assign rhs = $signed({(op_i == 1) && b_i[31], b_i});
  assign product = lhs * rhs;

  logic [5:0] remaining;
  logic [31:0] divisor, quotient, remainder;
  logic [32:0] trial;
  logic [31:0] q_next, r_next;
  logic negate_q, negate_r, want_r;
  assign trial = {remainder, quotient[31]} - {1'b0, divisor};
  assign q_next = {quotient[30:0], !trial[32]};
  assign r_next = trial[32] ? {remainder[30:0], quotient[31]} : trial[31:0];

  always_ff @(posedge clk_i) begin
    if (rst_i || consume_i) begin
      remaining <= 0;
      done_o <= 0;
    end else if (remaining != 0) begin
      quotient <= q_next;
      remainder <= r_next;
      remaining <= remaining - 1'b1;
      if (remaining == 1) begin
        done_o <= 1;
        result_o <= want_r ? (negate_r ? -r_next : r_next) :
                             (negate_q ? -q_next : q_next);
      end
    end else if (start_i && !done_o) begin
      if (!op_i[2]) begin
        done_o <= 1;
        result_o <= op_i == 0 ? product[31:0] : product[63:32];
      end else if (b_i == 0) begin
        done_o <= 1;
        result_o <= op_i[1] ? a_i : '1;
      end else begin
        remaining <= 32;
        quotient <= !op_i[0] && a_i[31] ? -a_i : a_i;
        divisor <= !op_i[0] && b_i[31] ? -b_i : b_i;
        remainder <= 0;
        negate_q <= !op_i[0] && (a_i[31] ^ b_i[31]);
        negate_r <= !op_i[0] && a_i[31];
        want_r <= op_i[1];
      end
    end
  end
endmodule
