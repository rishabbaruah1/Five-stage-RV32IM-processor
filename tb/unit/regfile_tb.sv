// Unit tests for the register file (suite U-RF).
//
// Inputs change on the falling clock edge. Reads are combinational, so read
// data is sampled shortly after the address changes, without a clock edge.
module regfile_tb;
  import tb_pkg::*;
  import rv32_pkg::*;

  localparam time CLK_PERIOD = 20ns;  // 50 MHz
  localparam time SETTLE = 1ns;       // lets combinational outputs update
  localparam int unsigned REG_COUNT = 1 << REG_ADDR_W;

  logic                  clk;
  logic [REG_ADDR_W-1:0] rs1_addr, rs2_addr, rd_addr;
  logic [XLEN-1:0]       rs1_data, rs2_data, rd_data;
  logic                  we;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  regfile dut (
      .clk_i(clk),
      .rs1_addr_i(rs1_addr),
      .rs1_data_o(rs1_data),
      .rs2_addr_i(rs2_addr),
      .rs2_data_o(rs2_data),
      .we_i(we),
      .rd_addr_i(rd_addr),
      .rd_data_i(rd_data)
  );

  // Holds the write inputs over exactly one rising edge. Waiting for that edge
  // first matters: the read checks take time without using the clock, so this
  // task can start in either half of a cycle.
  task automatic write_cycle(input logic enable, input int unsigned addr,
                             input logic [XLEN-1:0] data);
    if (addr >= REG_COUNT) $fatal(1, "testbench wrote to x%0d", addr);
    we      = enable;
    rd_addr = REG_ADDR_W'(addr);
    rd_data = data;
    @(posedge clk);
    @(negedge clk);
    we = 1'b0;
  endtask

  // Reads two registers at once, with no clock edge.
  task automatic check_read(input string what, input int unsigned addr1,
                            input logic [XLEN-1:0] want1, input int unsigned addr2,
                            input logic [XLEN-1:0] want2);
    rs1_addr = REG_ADDR_W'(addr1);
    rs2_addr = REG_ADDR_W'(addr2);
    #SETTLE;
    check_eq($sformatf("%s: x%0d on port 1", what, addr1), rs1_data, want1);
    check_eq($sformatf("%s: x%0d on port 2", what, addr2), rs2_data, want2);
  endtask

  // A different value for every register; x0 always reads as zero.
  function automatic logic [XLEN-1:0] pattern(input int unsigned addr, input logic invert);
    logic [XLEN-1:0] value;
    value = 32'hA5C3_0F00 + 32'(addr);
    if (addr == 0) return '0;
    return invert ? ~value : value;
  endfunction

  task automatic fill(input logic invert);
    for (int unsigned i = 1; i < REG_COUNT; i++) write_cycle(1'b1, i, pattern(i, invert));
  endtask

  // Both passes together write every bit of x1 to x31 as 0 and as 1. The ports
  // read different registers, so swapped or shared addresses are visible.
  task automatic test_read_write();
    for (int unsigned pass = 0; pass < 2; pass++) begin
      fill(pass[0]);
      for (int unsigned i = 0; i < REG_COUNT; i++) begin
        check_read("after writing all", i, pattern(i, pass[0]),
                   REG_COUNT - 1 - i, pattern(REG_COUNT - 1 - i, pass[0]));
      end
    end
  endtask

  task automatic test_write_enable();
    fill(1'b0);
    for (int unsigned i = 0; i < REG_COUNT; i++) write_cycle(1'b0, i, 32'hDEAD_BEEF);
    for (int unsigned i = 0; i < REG_COUNT; i++) begin
      check_read("after disabled writes", i, pattern(i, 1'b0), i, pattern(i, 1'b0));
    end
  endtask

  // The first check runs before any write. Memory contents are then random, so
  // relying on a power-up value of zero fails.
  task automatic test_x0();
    check_read("x0 before any write", 0, 32'h0, 0, 32'h0);
    write_cycle(1'b1, 1, 32'h1234_5678);
    write_cycle(1'b1, 0, 32'hFFFF_FFFF);
    check_read("x0 after a write to it", 0, 32'h0, 0, 32'h0);
    check_read("x1 is not disturbed", 1, 32'h1234_5678, 1, 32'h1234_5678);
  endtask

  // Reads and writes the same register in one cycle, as in "addi x5, x5, 1".
  task automatic test_same_cycle();
    logic [XLEN-1:0] old_value, new_value;
    old_value = 32'h0000_0011;
    write_cycle(1'b1, 5, old_value);
    repeat (4) begin
      new_value = ~old_value;
      we        = 1'b1;
      rd_addr   = 5'd5;
      rd_data   = new_value;
      check_read("old value before the edge", 5, old_value, 5, old_value);
      @(posedge clk);
      check_read("new value after the edge", 5, new_value, 5, new_value);
      @(negedge clk);
      old_value = new_value;
    end
    we = 1'b0;
  endtask

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    we       = 1'b0;
    rs1_addr = '0;
    rs2_addr = '0;
    rd_addr  = '0;
    rd_data  = '0;
    @(negedge clk);
    case (case_name)
      "read_write":   test_read_write();
      "write_enable": test_write_enable();
      "x0":           test_x0();
      "same_cycle":   test_same_cycle();
      default:        $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
