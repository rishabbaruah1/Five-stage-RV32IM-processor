// Reset synchronizer: reset asserts immediately, even without a clock, and is
// released on a clock edge.
//
// Only these two flops use an asynchronous reset. The rest of the design resets
// synchronously, because an asynchronous reset on registers that drive block RAM
// addresses can corrupt the memory contents on 7-series devices.
module reset_sync (
    input  logic clk_i,
    input  logic async_rst_i,  // active high, any timing
    output logic rst_o         // active high, released synchronously
);

  (* ASYNC_REG = "TRUE" *) logic stage1, stage2;

  always_ff @(posedge clk_i or posedge async_rst_i) begin
    if (async_rst_i) begin
      stage1 <= 1'b1;
      stage2 <= 1'b1;
    end else begin
      stage1 <= 1'b0;
      stage2 <= stage1;
    end
  end

  assign rst_o = stage2;

endmodule
