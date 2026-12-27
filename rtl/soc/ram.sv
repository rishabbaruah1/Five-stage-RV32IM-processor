// Main memory: block RAM with one read port for instruction fetch and one
// read/write port for data. Both are synchronous and hold their output while
// their enable is low.
//
// The data port reads the old value during a write. On 7-series block RAM that
// mode also makes a simultaneous fetch of the same address return the old
// instruction instead of undefined data.
module ram #(
    parameter int unsigned ADDR_W = 14,  // in 32-bit words
    parameter string INIT_FILE = ""
) (
    input  logic              clk_i,
    // Fetch port
    input  logic              a_en_i,
    input  logic [ADDR_W-1:0] a_addr_i,
    output logic [31:0]       a_rdata_o,
    // Data port
    input  logic              b_en_i,
    input  logic              b_we_i,
    input  logic [3:0]        b_be_i,
    input  logic [ADDR_W-1:0] b_addr_i,
    input  logic [31:0]       b_wdata_i,
    output logic [31:0]       b_rdata_o
);

  (* ram_style = "block" *)
  logic [31:0] mem[1 << ADDR_W];

  if (INIT_FILE != "") begin : g_init
    initial $readmemh(INIT_FILE, mem);
  end

  always_ff @(posedge clk_i) begin
    if (a_en_i) a_rdata_o <= mem[a_addr_i];
  end

  always_ff @(posedge clk_i) begin
    if (b_en_i) begin
      b_rdata_o <= mem[b_addr_i];
      for (int i = 0; i < 4; i++) begin
        if (b_we_i && b_be_i[i]) mem[b_addr_i][8*i+:8] <= b_wdata_i[8*i+:8];
      end
    end
  end

endmodule
