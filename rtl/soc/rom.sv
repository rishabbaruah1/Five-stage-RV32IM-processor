// Boot ROM: read-only block RAM with a fetch port and a data port.
module rom #(
    parameter int unsigned ADDR_W = 10,  // in 32-bit words
    parameter string INIT_FILE = ""
) (
    input  logic              clk_i,
    input  logic              a_en_i,
    input  logic [ADDR_W-1:0] a_addr_i,
    output logic [31:0]       a_rdata_o,
    input  logic              b_en_i,
    input  logic [ADDR_W-1:0] b_addr_i,
    output logic [31:0]       b_rdata_o
);

  (* rom_style = "block" *)
  logic [31:0] mem[1 << ADDR_W];

  if (INIT_FILE != "") begin : g_init
    initial $readmemh(INIT_FILE, mem);
  end

  always_ff @(posedge clk_i) begin
    if (a_en_i) a_rdata_o <= mem[a_addr_i];
    if (b_en_i) b_rdata_o <= mem[b_addr_i];
  end

endmodule
