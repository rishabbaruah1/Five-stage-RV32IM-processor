// UART transmitter: one start bit, 8 data bits (lowest first), one stop bit.
module uart_tx (
    input  logic        clk_i,
    input  logic        rst_i,
    input  logic        enable_i,    // checked only between bytes
    input  logic [15:0] clks_per_bit_i,
    input  logic        valid_i,
    input  logic [7:0]  data_i,
    output logic        ready_o,     // data_i is taken in this cycle
    output logic        busy_o,
    output logic        txd_o
);

  localparam logic [3:0] FRAME_BITS = 4'd10;

  logic [9:0]  shift;      // bit 0 is on the line
  logic [3:0]  bits_left;  // 0 = idle
  logic [15:0] timer;
  logic        bit_done;

  assign bit_done = timer == 16'd0;
  assign busy_o   = bits_left != 4'd0;
  // Taking the next byte in the last cycle of a stop bit leaves no gap.
  assign ready_o  = enable_i && valid_i && (!busy_o || ((bits_left == 4'd1) && bit_done));
  assign txd_o    = shift[0];

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      shift     <= '1;
      bits_left <= '0;
      timer     <= '0;
    end else if (ready_o) begin
      shift     <= {1'b1, data_i, 1'b0};
      bits_left <= FRAME_BITS;
      timer     <= clks_per_bit_i - 16'd1;
    end else if (busy_o) begin
      if (bit_done) begin
        shift     <= {1'b1, shift[9:1]};
        bits_left <= bits_left - 4'd1;
        timer     <= clks_per_bit_i - 16'd1;
      end else begin
        timer <= timer - 16'd1;
      end
    end
  end

endmodule
