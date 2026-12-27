// UART receiver: samples each bit in its middle.
//
// The falling edge of the start bit is the only timing reference, so the error
// adds up until the stop bit is sampled 9.5 bit times later. A frame is read
// correctly while that error stays below half a bit, about 5%.
module uart_rx (
    input  logic        clk_i,
    input  logic        rst_i,
    input  logic        enable_i,
    input  logic [15:0] clks_per_bit_i,
    input  logic        rxd_i,          // already synchronized
    output logic        valid_o,        // one cycle
    output logic [7:0]  data_o,         // valid with valid_o
    output logic        frame_error_o   // one cycle, instead of valid_o
);

  typedef enum logic [2:0] { IDLE, START, DATA, STOP, WAIT_HIGH } state_e;
  state_e state;

  logic [15:0] timer;
  logic [2:0]  bit_index;
  logic        sample;
  assign sample = timer == 16'd0;

  always_ff @(posedge clk_i) begin
    valid_o       <= 1'b0;
    frame_error_o <= 1'b0;
    if (rst_i || !enable_i) begin
      state <= IDLE;
    end else begin
      timer <= sample ? clks_per_bit_i - 16'd1 : timer - 16'd1;
      case (state)
        IDLE: begin
          timer <= {1'b0, clks_per_bit_i[15:1]} - 16'd1;
          if (!rxd_i) state <= START;
        end
        START: begin
          bit_index <= '0;
          // A line that is high again was a glitch, not a start bit.
          if (sample) state <= rxd_i ? IDLE : DATA;
        end
        DATA: begin
          if (sample) begin
            data_o    <= {rxd_i, data_o[7:1]};
            bit_index <= bit_index + 3'd1;
            if (bit_index == 3'd7) state <= STOP;
          end
        end
        STOP: begin
          if (sample) begin
            valid_o       <= rxd_i;
            frame_error_o <= !rxd_i;
            state         <= rxd_i ? IDLE : WAIT_HIGH;
          end
        end
        // After a framing error the line may stay low for a long time (a break).
        // It must go high before the next start bit can be recognized.
        default: if (rxd_i) state <= IDLE;
      endcase
    end
  end

endmodule
