// Address decoder for both core ports.
//
//   Fetch port  RAM and ROM only, always one cycle.
//   Data port   RAM and ROM in two cycles, peripherals through the APB bridge.
//
// Every address bit is decoded. An address with nothing behind it, or a write
// to the ROM, completes with an error, which the core turns into a trap.
module soc_bus (
    input  logic                           clk_i,
    input  logic                           rst_i,
    // Core instruction port
    input  logic                           imem_en_i,
    // verilator lint_off UNUSEDSIGNAL
    input  logic [31:0]                    imem_addr_i,  // bits 1:0 are always zero
    // verilator lint_on UNUSEDSIGNAL
    output logic [31:0]                    imem_rdata_o,
    output logic                           imem_err_o,
    // Core data port
    input  logic                           dmem_req_i,
    input  logic                           dmem_we_i,
    input  logic [3:0]                     dmem_be_i,
    input  logic [31:0]                    dmem_addr_i,
    input  logic [31:0]                    dmem_wdata_i,
    output logic                           dmem_ready_o,
    output logic                           dmem_err_o,
    output logic [31:0]                    dmem_rdata_o,
    // RAM: port A = fetch, port B = data
    output logic                           ram_a_en_o,
    output logic [soc_pkg::RAM_ADDR_W-1:0] ram_a_addr_o,
    input  logic [31:0]                    ram_a_rdata_i,
    output logic                           ram_b_en_o,
    output logic                           ram_b_we_o,
    output logic [3:0]                     ram_b_be_o,
    output logic [soc_pkg::RAM_ADDR_W-1:0] ram_b_addr_o,
    output logic [31:0]                    ram_b_wdata_o,
    input  logic [31:0]                    ram_b_rdata_i,
    // ROM
    output logic                           rom_a_en_o,
    output logic [soc_pkg::ROM_ADDR_W-1:0] rom_a_addr_o,
    input  logic [31:0]                    rom_a_rdata_i,
    output logic                           rom_b_en_o,
    output logic [soc_pkg::ROM_ADDR_W-1:0] rom_b_addr_o,
    input  logic [31:0]                    rom_b_rdata_i,
    // APB
    output logic [soc_pkg::APB_SLAVES-1:0] psel_o,
    output logic                           penable_o,
    output logic                           pwrite_o,
    output logic [15:0]                    paddr_o,
    output logic [31:0]                    pwdata_o,
    input  logic [soc_pkg::APB_SLAVES-1:0] pready_i,
    input  logic [soc_pkg::APB_SLAVES-1:0] pslverr_i,
    input  logic [31:0]                    prdata_i[soc_pkg::APB_SLAVES]
);
  import soc_pkg::*;

  localparam int unsigned RAM_TAG = RAM_ADDR_W + 2;  // lowest address bit above the offset
  localparam int unsigned ROM_TAG = ROM_ADDR_W + 2;

  // ---- Fetch -----------------------------------------------------------------

  logic fetch_ram, fetch_rom;
  assign fetch_ram    = imem_addr_i[31:RAM_TAG] == RAM_BASE[31:RAM_TAG];
  assign fetch_rom    = imem_addr_i[31:ROM_TAG] == ROM_BASE[31:ROM_TAG];
  assign ram_a_en_o   = imem_en_i && fetch_ram;
  assign rom_a_en_o   = imem_en_i && fetch_rom;
  assign ram_a_addr_o = imem_addr_i[RAM_TAG-1:2];
  assign rom_a_addr_o = imem_addr_i[ROM_TAG-1:2];

  logic instr_from_rom;
  always_ff @(posedge clk_i) begin
    if (imem_en_i) begin
      instr_from_rom <= fetch_rom;
      imem_err_o       <= !fetch_ram && !fetch_rom;
    end
  end
  assign imem_rdata_o = instr_from_rom ? rom_a_rdata_i : ram_a_rdata_i;

  // ---- Data: memories and errors ---------------------------------------------

  logic to_ram, to_rom, to_timer, to_periph, to_apb;
  assign to_ram    = dmem_addr_i[31:RAM_TAG] == RAM_BASE[31:RAM_TAG];
  assign to_rom    = dmem_addr_i[31:ROM_TAG] == ROM_BASE[31:ROM_TAG];
  assign to_timer  = dmem_addr_i[31:16] == TIMER_BASE[31:16];
  assign to_periph = dmem_addr_i[31:14] == PERIPH_BASE[31:14];
  assign to_apb    = to_timer || to_periph;

  // The reply comes one cycle after the request. In that cycle the request is
  // still active and must not start a second access.
  //
  // The address is decoded in the first cycle, and only registers see the result. A
  // read starts in the same cycle without waiting for it, because reading a memory
  // that was not addressed has no effect. A write waits for the second cycle.
  logic direct_ready, direct_err, reply_from_ram, reply_from_rom;
  logic start_direct;
  assign start_direct = dmem_req_i && !to_apb && !direct_ready;

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      direct_ready <= 1'b0;
    end else begin
      direct_ready <= start_direct;
    end
    direct_err     <= !(to_ram || (to_rom && !dmem_we_i));
    reply_from_ram <= to_ram;
    reply_from_rom <= to_rom;
  end

  assign ram_b_en_o    = !direct_ready || reply_from_ram;
  assign ram_b_we_o    = direct_ready && reply_from_ram && dmem_we_i;
  assign ram_b_be_o    = dmem_be_i;
  assign ram_b_addr_o  = dmem_addr_i[RAM_TAG-1:2];
  assign ram_b_wdata_o = dmem_wdata_i;
  assign rom_b_en_o    = !direct_ready;
  assign rom_b_addr_o  = dmem_addr_i[ROM_TAG-1:2];

  // ---- Data: peripherals -----------------------------------------------------

  logic        apb_ready, apb_err;
  logic [31:0] apb_rdata;
  logic [15:0] apb_addr;

  // The timer uses its whole 64 KiB region, the others 4 KiB each.
  assign paddr_o = psel_o[SLAVE_TIMER] ? apb_addr : {4'b0, apb_addr[11:0]};

  apb_bridge #(
      .SLAVES(APB_SLAVES)
  ) u_apb_bridge (
      .clk_i(clk_i),
      .rst_i(rst_i),
      .req_i(dmem_req_i && to_apb),
      .slave_i(to_timer ? 3'(SLAVE_TIMER) : {1'b0, dmem_addr_i[13:12]}),
      .we_i(dmem_we_i),
      .be_i(dmem_be_i),
      .addr_i(dmem_addr_i[15:0]),
      .wdata_i(dmem_wdata_i),
      .ready_o(apb_ready),
      .err_o(apb_err),
      .rdata_o(apb_rdata),
      .psel_o(psel_o),
      .penable_o(penable_o),
      .pwrite_o(pwrite_o),
      .paddr_o(apb_addr),
      .pwdata_o(pwdata_o),
      .pready_i(pready_i),
      .pslverr_i(pslverr_i),
      .prdata_i(prdata_i)
  );

  // ---- Data reply ------------------------------------------------------------

  assign dmem_ready_o = direct_ready || apb_ready;
  assign dmem_err_o   = apb_ready ? apb_err : direct_err;

  always_comb begin
    if (apb_ready)           dmem_rdata_o = apb_rdata;
    else if (reply_from_rom) dmem_rdata_o = rom_b_rdata_i;
    else                     dmem_rdata_o = ram_b_rdata_i;
  end

endmodule
