// Synchronous FIFO. The oldest entry is always visible on rdata_o.
// Pushing when full and popping when empty have no effect.
module fifo #(
    parameter int unsigned WIDTH = 8,
    parameter int unsigned DEPTH = 16  // a power of two
) (
    input  logic             clk_i,
    input  logic             rst_i,
    input  logic             push_i,
    input  logic [WIDTH-1:0] wdata_i,
    input  logic             pop_i,
    output logic [WIDTH-1:0] rdata_o,
    output logic             empty_o,
    output logic             full_o
);

  localparam int unsigned PTR_W = $clog2(DEPTH);

  logic [WIDTH-1:0] mem[DEPTH];
  // The extra top bit tells a full FIFO from an empty one.
  logic [PTR_W:0] wr_ptr, rd_ptr;

  assign empty_o = wr_ptr == rd_ptr;
  assign full_o  = wr_ptr == {~rd_ptr[PTR_W], rd_ptr[PTR_W-1:0]};
  assign rdata_o = mem[rd_ptr[PTR_W-1:0]];

  always_ff @(posedge clk_i) begin
    if (push_i && !full_o) mem[wr_ptr[PTR_W-1:0]] <= wdata_i;
  end

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      wr_ptr <= '0;
      rd_ptr <= '0;
    end else begin
      if (push_i && !full_o) wr_ptr <= wr_ptr + 1'b1;
      if (pop_i && !empty_o) rd_ptr <= rd_ptr + 1'b1;
    end
  end

endmodule
