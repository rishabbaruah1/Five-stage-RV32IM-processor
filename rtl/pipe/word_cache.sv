// Direct mapped, one word per line. The client supplies only successful fills.
// A store invalidates the matching line after the backing write completes.
module word_cache (
    input logic clk_i, clear_i,
    input logic [31:0] lookup_i,
    output logic hit_o,
    output logic [31:0] data_o,
    input logic update_i, invalidate_i,
    input logic [31:0] address_i, data_i
);
  logic [63:0] valid;
  logic [23:0] tags[64];
  logic [31:0] words[64];
  assign hit_o = valid[lookup_i[7:2]] && tags[lookup_i[7:2]] == lookup_i[31:8];
  assign data_o = words[lookup_i[7:2]];
  always_ff @(posedge clk_i) begin
    if (clear_i) valid <= 0;
    else if (update_i) begin
      valid[address_i[7:2]] <= !invalidate_i;
      tags[address_i[7:2]] <= address_i[31:8];
      words[address_i[7:2]] <= data_i;
    end
  end
endmodule
