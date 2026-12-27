// Interrupt controller: combines peripheral requests into the core's external
// interrupt. Requests are levels, so software clears them in the peripheral.
// Registers: docs/registers.md
module intc #(
    parameter int unsigned SOURCES = 2
) (
    input  logic               clk_i,
    input  logic               rst_i,
    // APB, no wait states
    input  logic               psel_i,
    input  logic               penable_i,
    input  logic               pwrite_i,
    input  logic [15:0]        paddr_i,
    input  logic [31:0]        pwdata_i,
    output logic               pslverr_o,
    output logic [31:0]        prdata_o,
    input  logic [SOURCES-1:0] irq_i,
    output logic               irq_o
);

  localparam logic [15:0] REG_PENDING = 16'h00;
  localparam logic [15:0] REG_ENABLE  = 16'h04;

  logic [SOURCES-1:0] enable;

  always_comb begin
    pslverr_o = 1'b0;
    prdata_o  = '0;
    case (paddr_i)
      REG_PENDING: prdata_o = 32'(irq_i);
      REG_ENABLE:  prdata_o = 32'(enable);
      default:     pslverr_o = 1'b1;
    endcase
  end

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      enable <= '0;
    end else if (psel_i && penable_i && pwrite_i && (paddr_i == REG_ENABLE)) begin
      enable <= pwdata_i[SOURCES-1:0];
    end
  end

  assign irq_o = |(irq_i & enable);

  // Only one bit per source is implemented.
  logic unused;
  assign unused = &{1'b0, pwdata_i[31:SOURCES]};

endmodule
