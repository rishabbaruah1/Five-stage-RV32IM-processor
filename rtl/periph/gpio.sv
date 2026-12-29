// 32-bit GPIO with edge interrupts. Registers: docs/registers.md
module gpio (
    input  logic        clk_i,
    input  logic        rst_i,
    // APB, no wait states
    input  logic        psel_i,
    input  logic        penable_i,
    input  logic        pwrite_i,
    input  logic [15:0] paddr_i,
    input  logic [31:0] pwdata_i,
    output logic        pslverr_o,
    output logic [31:0] prdata_o,
    // Pins
    input  logic [31:0] pin_i,  // asynchronous
    output logic [31:0] pin_o,
    output logic [31:0] pin_oe_o,
    output logic        irq_o
);

  localparam logic [15:0] REG_IN       = 16'h00;
  localparam logic [15:0] REG_OUT      = 16'h04;
  localparam logic [15:0] REG_OE       = 16'h08;
  localparam logic [15:0] REG_SET      = 16'h0C;
  localparam logic [15:0] REG_CLR      = 16'h10;
  localparam logic [15:0] REG_RISE_IE  = 16'h14;
  localparam logic [15:0] REG_FALL_IE  = 16'h18;
  localparam logic [15:0] REG_IRQ_STAT = 16'h1C;

  logic write;
  assign write = psel_i && penable_i && pwrite_i;

  logic [31:0] pin_sync, pin_previous, rise_enable, fall_enable, irq_status, events;

  synchronizer #(.WIDTH(32)) u_pin_sync (
      .clk_i(clk_i), .rst_i(rst_i), .async_i(pin_i), .sync_o(pin_sync)
  );

  assign events = (pin_sync & ~pin_previous & rise_enable) |
                  (~pin_sync & pin_previous & fall_enable);

  always_comb begin
    pslverr_o = 1'b0;
    prdata_o  = '0;
    case (paddr_i)
      REG_IN:           prdata_o = pin_sync;
      REG_OUT:          prdata_o = pin_o;
      REG_OE:           prdata_o = pin_oe_o;
      REG_SET, REG_CLR: ;  // write only
      REG_RISE_IE:      prdata_o = rise_enable;
      REG_FALL_IE:      prdata_o = fall_enable;
      REG_IRQ_STAT:     prdata_o = irq_status;
      default:          pslverr_o = 1'b1;
    endcase
  end

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      pin_o        <= '0;
      pin_oe_o     <= '0;
      rise_enable  <= '0;
      fall_enable  <= '0;
      irq_status   <= '0;
      pin_previous <= '0;
    end else begin
      pin_previous <= pin_sync;
      irq_status   <= irq_status | events;
      if (write) begin
        case (paddr_i)
          REG_OUT:      pin_o       <= pwdata_i;
          REG_OE:       pin_oe_o    <= pwdata_i;
          REG_SET:      pin_o       <= pin_o | pwdata_i;
          REG_CLR:      pin_o       <= pin_o & ~pwdata_i;
          REG_RISE_IE:  rise_enable <= pwdata_i;
          REG_FALL_IE:  fall_enable <= pwdata_i;
          // An edge in the same cycle as the clear is kept.
          REG_IRQ_STAT: irq_status  <= (irq_status & ~pwdata_i) | events;
          default: ;
        endcase
      end
    end
  end

  assign irq_o = irq_status != '0;

endmodule
