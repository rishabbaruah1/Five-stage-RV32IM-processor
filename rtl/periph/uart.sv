// UART with 16-byte transmit and receive FIFOs. Registers: docs/registers.md
module uart #(
    parameter logic [15:0] DEFAULT_CLKS_PER_BIT = 16'd434  // 115,200 baud at 50 MHz
) (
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
    // Serial lines
    input  logic        rxd_i,  // asynchronous
    output logic        txd_o,
    output logic        irq_o
);

  localparam logic [15:0] REG_DATA    = 16'h00;
  localparam logic [15:0] REG_STATUS  = 16'h04;
  localparam logic [15:0] REG_CTRL    = 16'h08;
  localparam logic [15:0] REG_BAUDDIV = 16'h0C;
  localparam logic [15:0] MIN_CLKS_PER_BIT = 16'd16;

  logic access, write, read;
  assign access = psel_i && penable_i;
  assign write  = access && pwrite_i;
  assign read   = access && !pwrite_i;

  logic        tx_enable, rx_enable, rx_irq_enable, tx_irq_enable, loopback;
  logic [15:0] clks_per_bit;
  logic        overrun, frame_error, tx_overflow;  // sticky flags

  // ---- Transmit --------------------------------------------------------------

  logic       tx_push, tx_pop, tx_empty, tx_full, tx_busy, tx_line;
  logic [7:0] tx_data;
  assign tx_push = write && (paddr_i == REG_DATA);

  fifo u_tx_fifo (
      .clk_i(clk_i), .rst_i(rst_i), .push_i(tx_push), .wdata_i(pwdata_i[7:0]), .pop_i(tx_pop),
      .rdata_o(tx_data), .empty_o(tx_empty), .full_o(tx_full)
  );

  uart_tx u_tx (
      .clk_i(clk_i), .rst_i(rst_i), .enable_i(tx_enable), .clks_per_bit_i(clks_per_bit),
      .valid_i(!tx_empty), .data_i(tx_data), .ready_o(tx_pop), .busy_o(tx_busy), .txd_o(tx_line)
  );

  // The pin stays idle during loopback, so tests do not disturb the other side.
  assign txd_o = tx_line || loopback;

  // ---- Receive ---------------------------------------------------------------

  logic       rxd_sync, rx_valid, rx_frame_error, rx_pop, rx_empty, rx_full;
  logic [7:0] rx_byte, rx_data;
  assign rx_pop = read && (paddr_i == REG_DATA);

  synchronizer #(.RESET_VALUE(1'b1)) u_rxd_sync (
      .clk_i(clk_i), .rst_i(rst_i), .async_i(rxd_i), .sync_o(rxd_sync)
  );

  uart_rx u_rx (
      .clk_i(clk_i), .rst_i(rst_i), .enable_i(rx_enable), .clks_per_bit_i(clks_per_bit),
      .rxd_i(loopback ? tx_line : rxd_sync), .valid_o(rx_valid), .data_o(rx_byte),
      .frame_error_o(rx_frame_error)
  );

  fifo u_rx_fifo (
      .clk_i(clk_i), .rst_i(rst_i), .push_i(rx_valid), .wdata_i(rx_byte), .pop_i(rx_pop),
      .rdata_o(rx_data), .empty_o(rx_empty), .full_o(rx_full)
  );

  // ---- Registers -------------------------------------------------------------

  logic [31:0] status;
  assign status = {25'b0, tx_overflow, frame_error, overrun, tx_empty && !tx_busy, tx_full,
                   tx_empty, !rx_empty};

  always_comb begin
    pslverr_o = 1'b0;
    prdata_o  = '0;
    case (paddr_i)
      REG_DATA:    prdata_o = rx_empty ? 32'h8000_0000 : {24'b0, rx_data};
      REG_STATUS:  prdata_o = status;
      REG_CTRL:    prdata_o = {27'b0, loopback, tx_irq_enable, rx_irq_enable, rx_enable, tx_enable};
      REG_BAUDDIV: prdata_o = {16'b0, clks_per_bit};
      default:     pslverr_o = 1'b1;
    endcase
  end

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      {loopback, tx_irq_enable, rx_irq_enable, rx_enable, tx_enable} <= '0;
      {tx_overflow, frame_error, overrun} <= '0;
      clks_per_bit <= DEFAULT_CLKS_PER_BIT;
    end else begin
      if (write) begin
        case (paddr_i)
          REG_STATUS:
            {tx_overflow, frame_error, overrun} <= {tx_overflow, frame_error, overrun} &
                                                   ~pwdata_i[6:4];
          REG_CTRL:
            {loopback, tx_irq_enable, rx_irq_enable, rx_enable, tx_enable} <= pwdata_i[4:0];
          REG_BAUDDIV:
            clks_per_bit <= (pwdata_i[15:0] < MIN_CLKS_PER_BIT) ? MIN_CLKS_PER_BIT : pwdata_i[15:0];
          default: ;
        endcase
      end
      // Placed after the clear, so an event in the same cycle is kept.
      if (tx_push && tx_full)   tx_overflow <= 1'b1;
      if (rx_frame_error)       frame_error <= 1'b1;
      if (rx_valid && rx_full)  overrun     <= 1'b1;
    end
  end

  logic unused;
  assign unused = &{1'b0, pwdata_i[31:16]};

  assign irq_o = (rx_irq_enable && !rx_empty) || (tx_irq_enable && tx_empty);

endmodule
