// System information and test registers. Registers: docs/registers.md
module sysinfo #(
    parameter logic [31:0] CLK_HZ = 32'd50_000_000
) (
    input  logic        clk_i,
    input  logic        rst_i,
    // APB, no wait states
    input  logic        psel_i,
    input  logic        penable_i,
    input  logic        pwrite_i,
    input  logic [15:0] paddr_i,
    input  logic [31:0] pwdata_i,
    output logic        pslverr_o,
    output logic [31:0] prdata_o,
    output logic [31:0] test_o  // result of a self-test program, watched by simulation
);

  localparam logic [15:0] REG_ID      = 16'h00;
  localparam logic [15:0] REG_CLK_HZ  = 16'h04;
  localparam logic [15:0] REG_SCRATCH = 16'h08;
  localparam logic [15:0] REG_TEST    = 16'h0C;
  localparam logic [31:0] SOC_ID = 32'h5256_3332;  // ASCII "RV32"

  logic [31:0] scratch;

  always_comb begin
    pslverr_o = 1'b0;
    prdata_o  = '0;
    case (paddr_i)
      REG_ID:      prdata_o = SOC_ID;
      REG_CLK_HZ:  prdata_o = CLK_HZ;
      REG_SCRATCH: prdata_o = scratch;
      REG_TEST:    prdata_o = test_o;
      default:     pslverr_o = 1'b1;
    endcase
  end

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      scratch <= '0;
      test_o  <= '0;
    end else if (psel_i && penable_i && pwrite_i) begin
      case (paddr_i)
        REG_SCRATCH: scratch <= pwdata_i;
        REG_TEST:    test_o  <= pwdata_i;
        default: ;
      endcase
    end
  end

endmodule
