// Runs one RISC-V program on the core with a simple memory (suites I-ISA, I-TRAP).
//
// The program checks itself and reports through these registers:
//   0xF000_0000  end the test: 1 = pass, (n * 2) + 1 = check n failed
//   0xF000_0004  count one successful comparison
//
// +waits=N adds up to N random wait cycles to every data access.
module core_tb;
  import tb_pkg::*;

  localparam time CLK_PERIOD = 20ns;
  localparam logic [31:0] RAM_BASE = 32'h8000_0000;
  localparam int unsigned RAM_WORDS = 1 << 19;  // 2 MiB; official tests need more than the SoC has
  localparam logic [31:0] REG_EXIT = 32'hF000_0000;
  localparam logic [31:0] REG_CHECK = 32'hF000_0004;

  logic        clk, rst;
  logic        imem_en, dmem_req, dmem_we, dmem_ready;
  logic [31:0] imem_addr, imem_rdata, dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0]  dmem_be;
  logic [31:0] ram[RAM_WORDS];

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  rv32_core #(.RESET_PC(RAM_BASE)) dut (
      .clk_i(clk), .rst_i(rst), .imem_en_o(imem_en), .imem_addr_o(imem_addr),
      .imem_rdata_i(imem_rdata), .dmem_req_o(dmem_req), .dmem_we_o(dmem_we), .dmem_be_o(dmem_be),
      .dmem_addr_o(dmem_addr), .dmem_wdata_o(dmem_wdata), .dmem_ready_i(dmem_ready),
      .dmem_rdata_i(dmem_rdata)
  );

  function automatic logic in_ram(input logic [31:0] addr);
    return (addr - RAM_BASE) < (RAM_WORDS * 4);
  endfunction

  function automatic int unsigned index(input logic [31:0] addr);
    return (addr - RAM_BASE) >> 2;
  endfunction

  always_ff @(posedge clk) begin
    if (imem_en) imem_rdata <= in_ram(imem_addr) ? ram[index(imem_addr)] : 32'h0;
  end

  int unsigned max_waits, waits_left;
  always_ff @(posedge clk) begin
    dmem_ready <= 1'b0;
    if (rst) begin
      waits_left <= 0;
    end else if (dmem_req && !dmem_ready) begin
      if (waits_left != 0) begin
        waits_left <= waits_left - 1;
      end else begin
        dmem_ready <= 1'b1;
        waits_left <= $urandom_range(max_waits);
        if (in_ram(dmem_addr)) begin
          dmem_rdata <= ram[index(dmem_addr)];
          for (int i = 0; i < 4; i++) begin
            if (dmem_we && dmem_be[i]) ram[index(dmem_addr)][8*i+:8] <= dmem_wdata[8*i+:8];
          end
        end else if (dmem_we && dmem_addr == REG_CHECK) begin
          count_check();
        end else if (dmem_we && dmem_addr == REG_EXIT) begin
          if (dmem_wdata != 32'd1) begin
            report_error($sformatf("program check %0d failed", dmem_wdata >> 1));
          end
          finish_test(32'($time / CLK_PERIOD));
        end else begin
          report_error($sformatf("access to unmapped address 0x%08x", dmem_addr));
          finish_test(32'($time / CLK_PERIOD));
        end
      end
    end
  end

  string image;
  initial begin
    start_wave();
    if (!$value$plusargs("image=%s", image)) $fatal(1, "missing +image=<hex file>");
    if (!$value$plusargs("waits=%d", max_waits)) max_waits = 0;
    $readmemh(image, ram);
    rst = 1'b1;
    repeat (3) @(negedge clk);
    rst = 1'b0;
  end

endmodule
