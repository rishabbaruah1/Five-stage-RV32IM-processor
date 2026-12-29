// The complete SoC without any FPGA-specific parts.
module soc_top #(
`ifdef EXTERNAL_ARRAYS
    parameter logic [31:0] CLK_HZ = 32'd25_000_000,
`else
    parameter logic [31:0] CLK_HZ = 32'd50_000_000,
`endif
    parameter ROM_INIT = "",
    parameter RAM_INIT = ""
) (
`ifdef EXTERNAL_ARRAYS
    // Memory macro boundary. Both read ports have registered responses.
    output logic ram_a_en, ram_b_en, ram_b_we, rom_a_en, rom_b_en,
    output logic [soc_pkg::RAM_ADDR_W-1:0] ram_a_addr, ram_b_addr,
    output logic [soc_pkg::ROM_ADDR_W-1:0] rom_a_addr, rom_b_addr,
    output logic [3:0] ram_b_be,
    output logic [31:0] ram_b_wdata,
    input logic [31:0] ram_a_rdata, ram_b_rdata, rom_a_rdata, rom_b_rdata,
`endif
    input  logic        clk_i,
    input  logic        rst_i,        // synchronous, active high
    input  logic        uart_rxd_i,
    output logic        uart_txd_o,
    input  logic [31:0] gpio_i,
    output logic [31:0] gpio_o,
    output logic [31:0] gpio_oe_o,
    output logic [31:0] test_o        // result register, watched by testbenches
);
  import soc_pkg::*;

  localparam logic [31:0] BAUD = 32'd115_200;
  localparam logic [31:0] CLKS_PER_BIT = (CLK_HZ + BAUD / 2) / BAUD;

  logic        imem_en, imem_err;
  logic [31:0] imem_addr, imem_rdata;
  logic        dmem_req, dmem_we, dmem_ready, dmem_err;
  logic [3:0]  dmem_be;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  logic        irq_external, irq_software, irq_timer, irq_uart, irq_gpio;

`ifdef PIPE5
  rv32_pipe #(.ICACHE(`IC), .DCACHE(`DC), .PREDICT(`BP), .RESET_PC(ROM_BASE)) u_core (
`else
  rv32_core #(.RESET_PC(ROM_BASE)) u_core (
`endif
      .clk_i(clk_i), .rst_i(rst_i),
      .imem_en_o(imem_en), .imem_addr_o(imem_addr), .imem_rdata_i(imem_rdata),
      .imem_err_i(imem_err),
      .dmem_req_o(dmem_req), .dmem_we_o(dmem_we), .dmem_be_o(dmem_be), .dmem_addr_o(dmem_addr),
      .dmem_wdata_o(dmem_wdata), .dmem_ready_i(dmem_ready), .dmem_err_i(dmem_err),
      .dmem_rdata_i(dmem_rdata),
      .irq_external_i(irq_external), .irq_software_i(irq_software), .irq_timer_i(irq_timer)
  );

`ifndef EXTERNAL_ARRAYS
  logic                  ram_a_en, ram_b_en, ram_b_we, rom_a_en, rom_b_en;
  logic [RAM_ADDR_W-1:0] ram_a_addr, ram_b_addr;
  logic [ROM_ADDR_W-1:0] rom_a_addr, rom_b_addr;
  logic [3:0]            ram_b_be;
  logic [31:0]           ram_a_rdata, ram_b_rdata, ram_b_wdata, rom_a_rdata, rom_b_rdata;
`endif

  logic [APB_SLAVES-1:0] psel, pslverr;
  logic                  penable, pwrite;
  logic [15:0]           paddr;
  logic [31:0]           pwdata, prdata[APB_SLAVES];

  soc_bus u_bus (
      .clk_i(clk_i), .rst_i(rst_i),
      .imem_en_i(imem_en), .imem_addr_i(imem_addr), .imem_rdata_o(imem_rdata),
      .imem_err_o(imem_err),
      .dmem_req_i(dmem_req), .dmem_we_i(dmem_we), .dmem_be_i(dmem_be), .dmem_addr_i(dmem_addr),
      .dmem_wdata_i(dmem_wdata), .dmem_ready_o(dmem_ready), .dmem_err_o(dmem_err),
      .dmem_rdata_o(dmem_rdata),
      .ram_a_en_o(ram_a_en), .ram_a_addr_o(ram_a_addr), .ram_a_rdata_i(ram_a_rdata),
      .ram_b_en_o(ram_b_en), .ram_b_we_o(ram_b_we), .ram_b_be_o(ram_b_be),
      .ram_b_addr_o(ram_b_addr), .ram_b_wdata_o(ram_b_wdata), .ram_b_rdata_i(ram_b_rdata),
      .rom_a_en_o(rom_a_en), .rom_a_addr_o(rom_a_addr), .rom_a_rdata_i(rom_a_rdata),
      .rom_b_en_o(rom_b_en), .rom_b_addr_o(rom_b_addr), .rom_b_rdata_i(rom_b_rdata),
      .psel_o(psel), .penable_o(penable), .pwrite_o(pwrite), .paddr_o(paddr), .pwdata_o(pwdata),
      .pready_i('1),  // no peripheral here needs wait states
      .pslverr_i(pslverr), .prdata_i(prdata)
  );

`ifndef EXTERNAL_ARRAYS
  ram #(.ADDR_W(RAM_ADDR_W), .INIT_FILE(RAM_INIT)) u_ram (
      .clk_i(clk_i), .a_en_i(ram_a_en), .a_addr_i(ram_a_addr), .a_rdata_o(ram_a_rdata),
      .b_en_i(ram_b_en), .b_we_i(ram_b_we), .b_be_i(ram_b_be), .b_addr_i(ram_b_addr),
      .b_wdata_i(ram_b_wdata), .b_rdata_o(ram_b_rdata)
  );

  rom #(.ADDR_W(ROM_ADDR_W), .INIT_FILE(ROM_INIT)) u_rom (
      .clk_i(clk_i), .a_en_i(rom_a_en), .a_addr_i(rom_a_addr), .a_rdata_o(rom_a_rdata),
      .b_en_i(rom_b_en), .b_addr_i(rom_b_addr), .b_rdata_o(rom_b_rdata)
  );

`endif

  uart #(.DEFAULT_CLKS_PER_BIT(CLKS_PER_BIT[15:0])) u_uart (
      .clk_i(clk_i), .rst_i(rst_i), .psel_i(psel[SLAVE_UART]), .penable_i(penable),
      .pwrite_i(pwrite), .paddr_i(paddr), .pwdata_i(pwdata), .pslverr_o(pslverr[SLAVE_UART]),
      .prdata_o(prdata[SLAVE_UART]), .rxd_i(uart_rxd_i), .txd_o(uart_txd_o), .irq_o(irq_uart)
  );

  gpio u_gpio (
      .clk_i(clk_i), .rst_i(rst_i), .psel_i(psel[SLAVE_GPIO]), .penable_i(penable),
      .pwrite_i(pwrite), .paddr_i(paddr), .pwdata_i(pwdata), .pslverr_o(pslverr[SLAVE_GPIO]),
      .prdata_o(prdata[SLAVE_GPIO]), .pin_i(gpio_i), .pin_o(gpio_o), .pin_oe_o(gpio_oe_o),
      .irq_o(irq_gpio)
  );

  intc u_intc (
      .clk_i(clk_i), .rst_i(rst_i), .psel_i(psel[SLAVE_INTC]), .penable_i(penable),
      .pwrite_i(pwrite), .paddr_i(paddr), .pwdata_i(pwdata), .pslverr_o(pslverr[SLAVE_INTC]),
      .prdata_o(prdata[SLAVE_INTC]), .irq_i({irq_gpio, irq_uart}), .irq_o(irq_external)
  );

  sysinfo #(.CLK_HZ(CLK_HZ)) u_sysinfo (
      .clk_i(clk_i), .rst_i(rst_i), .psel_i(psel[SLAVE_INFO]), .penable_i(penable),
      .pwrite_i(pwrite), .paddr_i(paddr), .pwdata_i(pwdata), .pslverr_o(pslverr[SLAVE_INFO]),
      .prdata_o(prdata[SLAVE_INFO]), .test_o(test_o)
  );

  timer u_timer (
      .clk_i(clk_i), .rst_i(rst_i), .psel_i(psel[SLAVE_TIMER]), .penable_i(penable),
      .pwrite_i(pwrite), .paddr_i(paddr), .pwdata_i(pwdata), .pslverr_o(pslverr[SLAVE_TIMER]),
      .prdata_o(prdata[SLAVE_TIMER]), .irq_timer_o(irq_timer), .irq_software_o(irq_software)
  );

endmodule
