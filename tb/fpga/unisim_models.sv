// Minimal models of the three AMD primitives that basys3_top uses, so that the
// board wrapper can be simulated and linted without Vivado. They cover only the
// settings used there. Vivado uses its own libraries instead of this file.

// verilator lint_off DECLFILENAME
module MMCME2_BASE #(
    parameter real CLKIN1_PERIOD = 0.0,
    parameter real CLKFBOUT_MULT_F = 5.0,
    parameter real CLKOUT0_DIVIDE_F = 1.0
) (
    input  logic CLKIN1,
    input  logic CLKFBIN,
    output logic CLKFBOUT,
    output logic CLKOUT0,
    output logic LOCKED,
    input  logic PWRDWN,
    input  logic RST
);
  localparam int unsigned LOCK_CYCLES = 20;
  localparam int HALF_PERIOD_PS =
      $rtoi(CLKIN1_PERIOD * 1000.0 * CLKOUT0_DIVIDE_F / CLKFBOUT_MULT_F / 2.0);

  int unsigned cycles;
  initial cycles = 0;
  always @(posedge CLKIN1) if (cycles < LOCK_CYCLES) cycles <= cycles + 1;
  assign LOCKED = cycles == LOCK_CYCLES;
  assign CLKFBOUT = CLKIN1;

  initial begin
    CLKOUT0 = 1'b0;
    forever #(HALF_PERIOD_PS * 1ps) CLKOUT0 = ~CLKOUT0;
  end

  logic unused;
  assign unused = &{1'b0, CLKFBIN, PWRDWN, RST};
endmodule

module BUFG (
    input  logic I,
    output logic O
);
  assign O = I;
endmodule

module IOBUF (
    input  logic I,
    output logic O,
    input  logic T,
    inout  wire  IO
);
  assign IO = T ? 1'bz : I;
  assign O  = IO;
endmodule
