// Unit tests for the load/store unit (suite U-LSU).
//
// The testbench is a memory with a chosen number of wait cycles. It answers one
// cycle after a request at the earliest, like the real bus.
module lsu_tb;
  import tb_pkg::*;
  import rv32_pkg::*;

  localparam time CLK_PERIOD = 20ns;
  localparam logic [31:0] WORD = 32'h8899_7F01;  // bytes 0x01, 0x7F, 0x99, 0x88

  logic        clk, rst;
  logic        load, store, is_unsigned;
  mem_size_e   size;
  logic [31:0] addr, wdata, rdata;
  logic        misaligned, busy, done, err;
  logic        bus_req, bus_we, bus_ready, bus_err;
  logic [3:0]  bus_be;
  logic [31:0] bus_addr, bus_wdata, bus_rdata;

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  lsu dut (
      .clk_i(clk), .rst_i(rst), .load_i(load), .store_i(store), .size_i(size),
      .unsigned_i(is_unsigned), .addr_i(addr), .wdata_i(wdata), .misaligned_o(misaligned),
      .busy_o(busy), .done_o(done), .err_o(err), .rdata_o(rdata), .req_o(bus_req), .we_o(bus_we),
      .be_o(bus_be), .addr_o(bus_addr), .wdata_o(bus_wdata), .ready_i(bus_ready), .err_i(bus_err),
      .rdata_i(bus_rdata)
  );

  // The request and everything with it must not change while the bus is busy.
  assert property (@(posedge clk) disable iff (rst)
                   bus_req && !bus_ready |=>
                   bus_req && $stable({bus_we, bus_be, bus_addr, bus_wdata}))
  else $error("bus request changed before it completed");

  // Runs one access and leaves it active in the cycle where it completes.
  task automatic start_access(input logic is_load, input mem_size_e size_value,
                              input logic unsigned_value, input logic [31:0] addr_value,
                              input logic [31:0] wdata_value, input int unsigned waits);
    load        = is_load;
    store       = !is_load;
    size        = size_value;
    is_unsigned = unsigned_value;
    addr        = addr_value;
    wdata       = wdata_value;
    bus_ready   = 1'b0;
    repeat (waits + 1) begin
      #1;
      check_eq("not done while waiting", 32'(done), 0);
      @(negedge clk);
      check_eq("busy after the first cycle", 32'(busy), 1);
    end
    bus_ready = 1'b1;
    #1;
    check_eq("done with ready", 32'(done), 1);
  endtask

  task automatic end_access();
    @(negedge clk);
    load      = 1'b0;
    store     = 1'b0;
    bus_ready = 1'b0;
    #1;
    check_eq("idle afterwards", 32'({bus_req, busy, done}), 0);
  endtask

  task automatic check_load(input mem_size_e size_value, input logic unsigned_value,
                            input logic [31:0] addr_value, input logic [31:0] want);
    start_access(1'b1, size_value, unsigned_value, addr_value, 32'h0, 0);
    check_eq($sformatf("load from 0x%08x", addr_value), rdata, want);
    check_eq("read, not write", 32'(bus_we), 0);
    check_eq("word address", bus_addr, addr_value & ~32'h3);
    end_access();
  endtask

  task automatic check_store(input mem_size_e size_value, input logic [31:0] addr_value,
                             input logic [3:0] want_be, input logic [31:0] want_lanes);
    logic [31:0] mask;
    start_access(1'b0, size_value, 1'b0, addr_value, 32'hC0DE_FACE, 0);
    mask = {{8{bus_be[3]}}, {8{bus_be[2]}}, {8{bus_be[1]}}, {8{bus_be[0]}}};
    check_eq($sformatf("byte enables at 0x%08x", addr_value), 32'(bus_be), 32'(want_be));
    check_eq("data on enabled lanes", bus_wdata & mask, want_lanes);
    check_eq("write", 32'(bus_we), 1);
    end_access();
  endtask

  task automatic check_misaligned(input logic is_load, input mem_size_e size_value,
                                  input logic [31:0] addr_value, input logic want);
    load  = is_load;
    store = !is_load;
    size  = size_value;
    addr  = addr_value;
    #1;
    check_eq($sformatf("misaligned size %0d at 0x%08x", size_value, addr_value), 32'(misaligned),
             32'(want));
    check_eq("request only if aligned", 32'(bus_req), 32'(!want));
    load  = 1'b0;
    store = 1'b0;
    #1;
  endtask

  task automatic test_load_signed();
    check_load(SIZE_BYTE, 1'b0, 32'h100, 32'h0000_0001);
    check_load(SIZE_BYTE, 1'b0, 32'h101, 32'h0000_007F);
    check_load(SIZE_BYTE, 1'b0, 32'h102, 32'hFFFF_FF99);
    check_load(SIZE_BYTE, 1'b0, 32'h103, 32'hFFFF_FF88);
    check_load(SIZE_HALF, 1'b0, 32'h100, 32'h0000_7F01);
    check_load(SIZE_HALF, 1'b0, 32'h102, 32'hFFFF_8899);
  endtask

  task automatic test_load_unsigned();
    check_load(SIZE_BYTE, 1'b1, 32'h100, 32'h0000_0001);
    check_load(SIZE_BYTE, 1'b1, 32'h102, 32'h0000_0099);
    check_load(SIZE_BYTE, 1'b1, 32'h103, 32'h0000_0088);
    check_load(SIZE_HALF, 1'b1, 32'h102, 32'h0000_8899);
  endtask

  task automatic test_misaligned(input logic is_load);
    for (int unsigned offset = 0; offset < 4; offset++) begin
      check_misaligned(is_load, SIZE_BYTE, 32'h200 + 32'(offset), 1'b0);
      check_misaligned(is_load, SIZE_HALF, 32'h200 + 32'(offset), offset[0]);
      check_misaligned(is_load, SIZE_WORD, 32'h200 + 32'(offset), offset != 0);
    end
  endtask

  // Random accesses, each held for a random number of wait cycles.
  task automatic test_wait_cycles();
    repeat (100) begin
      start_access(1'($urandom_range(1)), SIZE_WORD, 1'b0, $urandom & ~32'h3, $urandom,
                   $urandom_range(5));
      check_eq("data after waiting", rdata, WORD);
      end_access();
    end
  endtask

  task automatic test_error();
    bus_err = 1'b1;
    start_access(1'b1, SIZE_WORD, 1'b0, 32'h300, 32'h0, 1);
    check_eq("error on load", 32'(err), 1);
    end_access();
    start_access(1'b0, SIZE_BYTE, 1'b0, 32'h301, 32'h0, 0);
    check_eq("error on store", 32'(err), 1);
    end_access();
    bus_err = 1'b0;
    start_access(1'b1, SIZE_WORD, 1'b0, 32'h300, 32'h0, 0);
    check_eq("no error on the next access", 32'(err), 0);
    end_access();
  endtask

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    {load, store, is_unsigned, bus_ready, bus_err} = '0;
    size      = SIZE_WORD;
    addr      = '0;
    wdata     = '0;
    bus_rdata = WORD;
    rst       = 1'b1;
    repeat (2) @(negedge clk);
    rst = 1'b0;
    case (case_name)
      "load_word":        check_load(SIZE_WORD, 1'b0, 32'h100, WORD);
      "load_signed":      test_load_signed();
      "load_unsigned":    test_load_unsigned();
      "store_word":       check_store(SIZE_WORD, 32'h100, 4'b1111, 32'hC0DE_FACE);
      "store_half": begin
        check_store(SIZE_HALF, 32'h100, 4'b0011, 32'h0000_FACE);
        check_store(SIZE_HALF, 32'h102, 4'b1100, 32'hFACE_0000);
      end
      "store_byte": begin
        check_store(SIZE_BYTE, 32'h100, 4'b0001, 32'h0000_00CE);
        check_store(SIZE_BYTE, 32'h101, 4'b0010, 32'h0000_CE00);
        check_store(SIZE_BYTE, 32'h102, 4'b0100, 32'h00CE_0000);
        check_store(SIZE_BYTE, 32'h103, 4'b1000, 32'hCE00_0000);
      end
      "misaligned_load":  test_misaligned(1'b1);
      "misaligned_store": test_misaligned(1'b0);
      "wait_cycles":      test_wait_cycles();
      "error":            test_error();
      default:            $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
