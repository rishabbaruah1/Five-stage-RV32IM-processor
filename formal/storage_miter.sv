// One-step transition properties. Initial register and cache contents are arbitrary.
module storage_miter (
    input logic clk, we, clear, invalidate,
    input logic [4:0] rd, ra, rb,
    input logic [31:0] value, addr, lookup,
    output logic ok
);
  logic [31:0] qa, qb, word;
  logic hit;
  regfile rf (
      .clk_i(clk), .rs1_addr_i(ra), .rs2_addr_i(rb), .rs1_data_o(qa),
      .rs2_data_o(qb), .we_i(we), .rd_addr_i(rd), .rd_data_i(value)
  );
  word_cache cache (
      .clk_i(clk), .clear_i(clear), .lookup_i(lookup), .hit_o(hit), .data_o(word),
      .update_i(we), .invalidate_i(invalidate), .address_i(addr), .data_i(value)
  );

  logic prev_clear, prev_we, prev_invalidate, prev_hit;
  logic [4:0] prev_rd, prev_ra, prev_rb;
  logic [31:0] prev_value, prev_addr, prev_lookup, prev_qa, prev_qb, prev_word;
  always_ff @(posedge clk) begin
    prev_clear <= clear;
    prev_we <= we;
    prev_invalidate <= invalidate;
    prev_rd <= rd;
    prev_ra <= ra;
    prev_rb <= rb;
    prev_qa <= qa;
    prev_qb <= qb;
    prev_value <= value;
    prev_addr <= addr;
    prev_lookup <= lookup;
    prev_hit <= hit;
    prev_word <= word;
  end

  always_comb begin
    ok = (ra != 0 || qa == 0) && (rb != 0 || qb == 0) && (ra != rb || qa == qb);
    if (prev_we && ra != 0 && ra == prev_rd) ok &= qa == prev_value;
    else if (ra == prev_ra) ok &= qa == prev_qa;
    if (prev_we && rb != 0 && rb == prev_rd) ok &= qb == prev_value;
    else if (rb == prev_rb) ok &= qb == prev_qb;
    if (prev_clear) ok &= !hit;
    else if (prev_we && prev_addr[7:2] == lookup[7:2]) begin
      ok &= hit == (!prev_invalidate && prev_addr[31:8] == lookup[31:8]);
      if (hit) ok &= word == prev_value;
    end else if (prev_lookup[31:2] == lookup[31:2]) begin
      ok &= hit == prev_hit;
      if (hit) ok &= word == prev_word;
    end
  end
endmodule
