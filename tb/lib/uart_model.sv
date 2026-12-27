// The other end of a serial line: sends and receives 8N1 frames at any bit time.
module uart_model (
    output logic line_o,
    input  logic line_i
);
  import tb_pkg::*;

  initial line_o = 1'b1;

  task automatic send_frame(input logic [7:0] data, input logic stop, input time bit_time);
    logic [9:0] frame;
    frame = {stop, data, 1'b0};
    for (int i = 0; i < 10; i++) begin
      line_o = frame[i];
      wait_for(bit_time);
    end
    line_o = 1'b1;
  endtask

  task automatic send(input logic [7:0] data, input time bit_time);
    send_frame(data, 1'b1, bit_time);
  endtask

  // Waits for a start bit and samples every bit in its middle.
  task automatic receive(output logic [7:0] data, output logic valid, input time bit_time);
    valid = 1'b1;
    wait (line_i == 1'b0);
    wait_for(bit_time / 2);
    if (line_i != 1'b0) valid = 1'b0;
    for (int i = 0; i < 8; i++) begin
      wait_for(bit_time);
      data[i] = line_i;
    end
    wait_for(bit_time);
    if (line_i != 1'b1) valid = 1'b0;
  endtask

endmodule
