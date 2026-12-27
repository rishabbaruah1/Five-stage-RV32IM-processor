// Address map of the SoC. docs/architecture.md describes the regions.
package soc_pkg;

  localparam logic [31:0] ROM_BASE    = 32'h0000_1000;  //  4 KiB
  localparam logic [31:0] TIMER_BASE  = 32'h0200_0000;  // 64 KiB, CLINT layout
  localparam logic [31:0] PERIPH_BASE = 32'h1000_0000;  // four 4 KiB slots
  localparam logic [31:0] RAM_BASE    = 32'h8000_0000;  // 64 KiB

  // Memory sizes in 32-bit words, as address widths
  localparam int unsigned ROM_ADDR_W = 10;
  localparam int unsigned RAM_ADDR_W = 14;

  // APB slave numbers. The first four are also the slot numbers above PERIPH_BASE.
  localparam int unsigned APB_SLAVES = 5;
  localparam int unsigned SLAVE_UART = 0;
  localparam int unsigned SLAVE_GPIO = 1;
  localparam int unsigned SLAVE_INTC = 2;
  localparam int unsigned SLAVE_INFO = 3;
  localparam int unsigned SLAVE_TIMER = 4;

endpackage
