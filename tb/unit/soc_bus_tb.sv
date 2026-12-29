// Unit tests for the address decoder and APB bridge (suite U-BUS).
//
// The testbench plays the core on one side. On the other side are the real RAM
// and ROM, and five simple APB slaves that record what reaches them.
module soc_bus_tb;
  import tb_pkg::*;
  import soc_pkg::*;

  localparam time CLK_PERIOD = 20ns;
  localparam int unsigned RAM_CYCLES = 2;
  localparam int unsigned APB_CYCLES = 4;

  logic                  clk, rst;
  logic                  imem_en, imem_err;
  logic [31:0]           imem_addr, imem_rdata;
  logic                  req, we, ready, err;
  logic [3:0]            be;
  logic [31:0]           addr, wdata, rdata;
  logic                  ram_a_en, ram_b_en, ram_b_we, rom_a_en, rom_b_en;
  logic [3:0]            ram_b_be;
  logic [RAM_ADDR_W-1:0] ram_a_addr, ram_b_addr;
  logic [ROM_ADDR_W-1:0] rom_a_addr, rom_b_addr;
  logic [31:0]           ram_a_rdata, ram_b_rdata, ram_b_wdata, rom_a_rdata, rom_b_rdata;
  logic [APB_SLAVES-1:0] psel, pready, pslverr;
  logic                  penable, pwrite;
  logic [15:0]           paddr;
  logic [31:0]           pwdata, prdata[APB_SLAVES];

  initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD / 2) clk = ~clk;
  end

  soc_bus dut (
      .clk_i(clk), .rst_i(rst), .imem_en_i(imem_en), .imem_addr_i(imem_addr),
      .imem_rdata_o(imem_rdata), .imem_err_o(imem_err), .dmem_req_i(req), .dmem_we_i(we),
      .dmem_be_i(be), .dmem_addr_i(addr), .dmem_wdata_i(wdata), .dmem_ready_o(ready),
      .dmem_err_o(err), .dmem_rdata_o(rdata), .ram_a_en_o(ram_a_en), .ram_a_addr_o(ram_a_addr),
      .ram_a_rdata_i(ram_a_rdata), .ram_b_en_o(ram_b_en), .ram_b_we_o(ram_b_we),
      .ram_b_be_o(ram_b_be), .ram_b_addr_o(ram_b_addr), .ram_b_wdata_o(ram_b_wdata),
      .ram_b_rdata_i(ram_b_rdata), .rom_a_en_o(rom_a_en), .rom_a_addr_o(rom_a_addr),
      .rom_a_rdata_i(rom_a_rdata), .rom_b_en_o(rom_b_en), .rom_b_addr_o(rom_b_addr),
      .rom_b_rdata_i(rom_b_rdata), .psel_o(psel), .penable_o(penable), .pwrite_o(pwrite),
      .paddr_o(paddr), .pwdata_o(pwdata), .pready_i(pready), .pslverr_i(pslverr), .prdata_i(prdata)
  );

  ram #(.ADDR_W(RAM_ADDR_W)) u_ram (
      .clk_i(clk), .a_en_i(ram_a_en), .a_addr_i(ram_a_addr), .a_rdata_o(ram_a_rdata),
      .b_en_i(ram_b_en), .b_we_i(ram_b_we), .b_be_i(ram_b_be), .b_addr_i(ram_b_addr),
      .b_wdata_i(ram_b_wdata), .b_rdata_o(ram_b_rdata)
  );

  rom #(.ADDR_W(ROM_ADDR_W), .INIT_FILE("tb/unit/mem_init.hex")) u_rom (
      .clk_i(clk), .a_en_i(rom_a_en), .a_addr_i(rom_a_addr), .a_rdata_o(rom_a_rdata),
      .b_en_i(rom_b_en), .b_addr_i(rom_b_addr), .b_rdata_o(rom_b_rdata)
  );

  // APB slaves: each has one 32-bit register at every address, chosen waits, and
  // answers a read with its number and the address.
  int unsigned slave_waits, wait_count, transfers;
  logic        slave_error;
  logic [31:0] last_write, last_slave, last_addr;
  always_comb begin
    for (int i = 0; i < APB_SLAVES; i++) begin
      pready[i]  = psel[i] && penable && (wait_count == slave_waits);
      pslverr[i] = pready[i] && slave_error;
      prdata[i]  = {8'(i), 8'hA5, paddr};
    end
  end
  always_ff @(posedge clk) begin
    if (rst) begin
      wait_count <= 0;
      transfers  <= 0;
    end else if (penable) begin
      wait_count <= (pready != 0) ? 0 : wait_count + 1;
      if (pready != 0) begin
        transfers <= transfers + 1;
        last_addr <= 32'(paddr);
        for (int i = 0; i < APB_SLAVES; i++) if (psel[i]) last_slave <= i;
        if (pwrite) last_write <= pwdata;
      end
    end
  end

  // The core expects one reply per request, at least a cycle after it starts.
  assert property (@(posedge clk) disable iff (rst) ready |-> $past(req) && !$past(ready))
  else $error("reply without a pending request");

  // APB protocol rules
  assert property (@(posedge clk) disable iff (rst) $onehot0(psel))
  else $error("more than one slave selected");
  assert property (@(posedge clk) disable iff (rst) $rose(psel != 0) |-> !penable)
  else $error("transfer started without a setup phase");
  assert property (@(posedge clk) disable iff (rst) (psel != 0) && !penable |=> penable)
  else $error("setup phase longer than one cycle");
  assert property (@(posedge clk) disable iff (rst)
                   (psel != 0) && !(penable && (pready != 0)) |=>
                   $stable({psel, pwrite, paddr, pwdata}))
  else $error("APB signals changed during a transfer");
  assert property (@(posedge clk) disable iff (rst) penable && (pready != 0) |=> !penable)
  else $error("penable stayed high after the transfer");

  // One data access. Returns after the reply cycle.
  int unsigned access_cycles;
  logic        got_err;
  logic [31:0] got_rdata;
  task automatic access(input logic we_value, input logic [31:0] addr_value,
                        input logic [31:0] wdata_value, input logic [3:0] be_value);
    req   = 1'b1;
    we    = we_value;
    addr  = addr_value;
    wdata = wdata_value;
    be    = be_value;
    access_cycles = 0;
    do begin
      @(posedge clk);
      access_cycles++;
      #1;
    end while (!ready && access_cycles < 100);
    access_cycles++;  // the reply cycle itself
    got_err   = err;
    got_rdata = rdata;
    @(posedge clk);
    #1;
    req = 1'b0;
  endtask

  task automatic check_write(input logic [31:0] addr_value, input logic [31:0] data);
    access(1'b1, addr_value, data, 4'hF);
    check_eq($sformatf("write to 0x%08x accepted", addr_value), 32'(got_err), 0);
  endtask

  task automatic check_read(input logic [31:0] addr_value, input logic [31:0] want);
    access(1'b0, addr_value, 32'h0, 4'hF);
    check_eq($sformatf("read of 0x%08x accepted", addr_value), 32'(got_err), 0);
    check_eq($sformatf("read of 0x%08x", addr_value), got_rdata, want);
  endtask

  task automatic check_error(input logic we_value, input logic [31:0] addr_value);
    int unsigned count_before;
    count_before = transfers;
    access(we_value, addr_value, 32'hFFFF_FFFF, 4'hF);
    check_eq($sformatf("access to 0x%08x fails", addr_value), 32'(got_err), 1);
    check_eq("nothing reached a peripheral", transfers, count_before);
  endtask

  task automatic fetch(input logic [31:0] addr_value, input logic want_err,
                       input logic [31:0] want);
    imem_en   = 1'b1;
    imem_addr = addr_value;
    @(posedge clk);
    #1;
    imem_en = 1'b0;
    check_eq($sformatf("fetch error at 0x%08x", addr_value), 32'(imem_err), 32'(want_err));
    if (!want_err) check_eq($sformatf("fetch from 0x%08x", addr_value), imem_rdata, want);
  endtask

  // First and last word of an APB region reach the right slave and address.
  task automatic check_apb_region(input logic [31:0] base, input logic [31:0] size,
                                  input int unsigned slave);
    check_read(base, {8'(slave), 8'hA5, 16'h0});
    check_read(base + size - 4, {8'(slave), 8'hA5, 16'(size - 4)});
    check_write(base + 8, 32'h1234_0000 + slave);
    check_eq("slave that got the write", last_slave, slave);
    check_eq("write address", last_addr, 8);
    check_eq("write data", last_write, 32'h1234_0000 + slave);
  endtask

  // Every hole has the same low address bits as some RAM word, which must not change.
  task automatic test_holes();
    logic [31:0] value;
    int unsigned tried = 0;
    foreach (u_ram.mem[i]) u_ram.mem[i] = 32'(i);
    while (tried < 500) begin
      value = $urandom;
      // Half of the attempts differ from a real region in a single address bit.
      if ($urandom_range(1) == 0) begin
        case ($urandom_range(3))
          0:       value = RAM_BASE;
          1:       value = ROM_BASE;
          2:       value = TIMER_BASE;
          default: value = PERIPH_BASE;
        endcase
        value ^= 32'd1 << $urandom_range(31, 12);
      end
      value[1:0] = 2'b00;
      if (value inside {[32'h0000_1000:32'h0000_1FFF], [32'h0200_0000:32'h0200_FFFF],
                        [32'h1000_0000:32'h1000_3FFF], [32'h8000_0000:32'h8000_FFFF]}) continue;
      check_error(1'($urandom), value);
      check_eq("RAM is unchanged", u_ram.mem[value[15:2]], 32'(value[15:2]));
      tried++;
    end
  endtask

  // Random mix of RAM and APB traffic with random waits, next to constant fetches.
  task automatic test_random_traffic();
    logic [31:0] model[16];
    logic [31:0] value;
    int unsigned index;
    foreach (model[i]) begin
      model[i] = $urandom;
      check_write(RAM_BASE + 32'(4 * i), model[i]);
    end
    repeat (400) begin
      slave_waits = $urandom_range(3);
      index       = $urandom_range(15);
      value       = $urandom;
      case ($urandom_range(3))
        0: begin
          check_write(RAM_BASE + 32'(4 * index), value);
          model[index] = value;
        end
        1: check_read(RAM_BASE + 32'(4 * index), model[index]);
        2: check_read(PERIPH_BASE + 32'(4 * index), {8'd0, 8'hA5, 16'(4 * index)});
        default: begin
          check_write(TIMER_BASE + 32'(4 * index), value);
          check_eq("timer write data", last_write, value);
        end
      endcase
      fetch(RAM_BASE + 32'(4 * index), 1'b0, model[index]);
    end
  endtask

  task automatic test_latency();
    access(1'b0, RAM_BASE, 32'h0, 4'hF);
    check_eq("RAM read cycles", access_cycles, RAM_CYCLES);
    access(1'b1, RAM_BASE, 32'h0, 4'hF);
    check_eq("RAM write cycles", access_cycles, RAM_CYCLES);
    access(1'b0, ROM_BASE, 32'h0, 4'hF);
    check_eq("ROM read cycles", access_cycles, RAM_CYCLES);
    access(1'b0, 32'h4000_0000, 32'h0, 4'hF);
    check_eq("error cycles", access_cycles, RAM_CYCLES);
    access(1'b0, PERIPH_BASE, 32'h0, 4'hF);
    check_eq("APB read cycles", access_cycles, APB_CYCLES);
    access(1'b1, TIMER_BASE, 32'h0, 4'hF);
    check_eq("APB write cycles", access_cycles, APB_CYCLES);
  endtask

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    {imem_en, req, we, slave_error} = '0;
    be          = 4'hF;
    addr        = '0;
    wdata       = '0;
    imem_addr   = '0;
    slave_waits = 0;
    rst         = 1'b1;
    repeat (2) @(posedge clk);
    #1;
    rst = 1'b0;
    case (case_name)
      "ram_access": begin
        check_write(RAM_BASE + 32'h100, 32'hCAFE_F00D);
        check_read(RAM_BASE + 32'h100, 32'hCAFE_F00D);
        access(1'b1, RAM_BASE + 32'h100, 32'h0000_AA00, 4'b0010);
        check_read(RAM_BASE + 32'h100, 32'hCAFE_AA0D);
      end
      "ram_edges": begin
        check_write(RAM_BASE, 32'h0000_0001);
        check_write(RAM_BASE + 32'hFFFC, 32'h0000_0002);
        check_read(RAM_BASE, 32'h0000_0001);
        check_read(RAM_BASE + 32'hFFFC, 32'h0000_0002);
        check_error(1'b1, RAM_BASE - 4);
        check_error(1'b1, RAM_BASE + 32'h1_0000);
        check_read(RAM_BASE, 32'h0000_0001);
        check_read(RAM_BASE + 32'hFFFC, 32'h0000_0002);
      end
      "rom_edges": begin
        check_read(ROM_BASE, 32'h1122_3344);
        check_read(ROM_BASE + 12, 32'hDDEE_FF00);
        access(1'b0, ROM_BASE + 32'hFFC, 32'h0, 4'hF);
        check_eq("last ROM word is readable", 32'(got_err), 0);
        check_error(1'b0, ROM_BASE - 4);
        check_error(1'b0, ROM_BASE + 32'h1000);
      end
      "timer_region": begin
        check_apb_region(TIMER_BASE, 32'h1_0000, SLAVE_TIMER);
        check_error(1'b0, TIMER_BASE - 4);
        check_error(1'b0, TIMER_BASE + 32'h1_0000);
      end
      "peripheral_slots": begin
        check_apb_region(PERIPH_BASE, 32'h1000, SLAVE_UART);
        check_apb_region(PERIPH_BASE + 32'h1000, 32'h1000, SLAVE_GPIO);
        check_apb_region(PERIPH_BASE + 32'h2000, 32'h1000, SLAVE_INTC);
        check_apb_region(PERIPH_BASE + 32'h3000, 32'h1000, SLAVE_INFO);
        check_error(1'b0, PERIPH_BASE - 4);
        check_error(1'b0, PERIPH_BASE + 32'h4000);
      end
      "null_page": begin
        check_error(1'b0, 32'h0);
        check_error(1'b1, 32'h0);
        check_error(1'b0, 32'hFFC);
      end
      "holes": test_holes();
      "rom_write": begin
        check_error(1'b1, ROM_BASE);
        check_read(ROM_BASE, 32'h1122_3344);
      end
      "fetch_sources": begin
        check_write(RAM_BASE + 32'hFFFC, 32'h0BAD_CAFE);
        fetch(ROM_BASE + 4, 1'b0, 32'h5566_7788);
        fetch(RAM_BASE + 32'hFFFC, 1'b0, 32'h0BAD_CAFE);
        fetch(ROM_BASE, 1'b0, 32'h1122_3344);
      end
      "fetch_fault": begin
        fetch(32'h0, 1'b1, '0);
        fetch(ROM_BASE + 32'h1000, 1'b1, '0);
        fetch(TIMER_BASE, 1'b1, '0);
        fetch(PERIPH_BASE, 1'b1, '0);
        fetch(RAM_BASE + 32'h1_0000, 1'b1, '0);
        fetch(ROM_BASE, 1'b0, 32'h1122_3344);
      end
      "fetch_hold": begin
        fetch(ROM_BASE, 1'b0, 32'h1122_3344);
        imem_addr = 32'h0;
        repeat (3) begin
          @(posedge clk);
          #1;
          check_eq("held instruction", imem_rdata, 32'h1122_3344);
          check_eq("held error flag", 32'(imem_err), 0);
        end
      end
      "apb_word_only":
        for (int unsigned i = 0; i < 15; i++) begin
          access(i[0], PERIPH_BASE, 32'h0, 4'(i));
          check_eq($sformatf("byte enables 0x%0x are rejected", i), 32'(got_err), 1);
          check_eq("no transfer", transfers, 0);
        end
      "apb_error": begin
        slave_error = 1'b1;
        access(1'b0, PERIPH_BASE, 32'h0, 4'hF);
        check_eq("error from the slave", 32'(got_err), 1);
        slave_error = 1'b0;
        check_read(PERIPH_BASE, {8'd0, 8'hA5, 16'h0});
      end
      "apb_waits":
        for (int unsigned i = 0; i < 8; i++) begin
          slave_waits = i;
          check_read(PERIPH_BASE + 32'h1010, {8'd1, 8'hA5, 16'h0010});
          check_eq("cycles with waits", access_cycles, APB_CYCLES + i);
          check_eq("one transfer each", transfers, i + 1);
        end
      "random_traffic": test_random_traffic();
      "latency":        test_latency();
      default:          $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(32'($time / CLK_PERIOD));
  end

endmodule
