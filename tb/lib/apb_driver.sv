// APB master for the peripheral testbenches. Signals change just after the
// rising edge, like the registered outputs of apb_bridge.
module apb_driver (
    input  logic        clk_i,
    output logic        psel_o,
    output logic        penable_o,
    output logic        pwrite_o,
    output logic [15:0] paddr_o,
    output logic [31:0] pwdata_o,
    input  logic        pslverr_i,
    input  logic [31:0] prdata_i
);
  import tb_pkg::*;

  logic        last_error;
  logic [31:0] last_data;

  initial {psel_o, penable_o, pwrite_o, paddr_o, pwdata_o} = '0;

  task automatic transfer(input logic write_value, input logic [15:0] addr,
                          input logic [31:0] data);
    @(posedge clk_i);
    #1;
    psel_o   = 1'b1;
    pwrite_o = write_value;
    paddr_o  = addr;
    pwdata_o = data;
    @(posedge clk_i);
    #1;
    penable_o = 1'b1;
    @(negedge clk_i);
    last_error = pslverr_i;
    last_data  = prdata_i;
    @(posedge clk_i);
    #1;
    psel_o    = 1'b0;
    penable_o = 1'b0;
  endtask

  task automatic write(input logic [15:0] addr, input logic [31:0] data);
    transfer(1'b1, addr, data);
    check_eq($sformatf("write to 0x%04x accepted", addr), 32'(last_error), 0);
  endtask

  task automatic read(input logic [15:0] addr, output logic [31:0] data);
    transfer(1'b0, addr, 32'h0);
    check_eq($sformatf("read of 0x%04x accepted", addr), 32'(last_error), 0);
    data = last_data;
  endtask

  task automatic check(input string what, input logic [15:0] addr, input logic [31:0] want);
    logic [31:0] data;
    read(addr, data);
    check_eq(what, data, want);
  endtask

  task automatic check_undefined(input logic [15:0] addr);
    transfer(1'b0, addr, 32'h0);
    check_eq($sformatf("read of undefined 0x%04x fails", addr), 32'(last_error), 1);
    transfer(1'b1, addr, 32'hFFFF_FFFF);
    check_eq($sformatf("write to undefined 0x%04x fails", addr), 32'(last_error), 1);
  endtask

endmodule
