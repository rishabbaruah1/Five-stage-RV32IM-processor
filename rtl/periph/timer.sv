// Machine timer and software interrupt, with the register layout of the RISC-V
// CLINT. mtime counts every clock cycle. Registers: docs/registers.md
module timer (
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
    output logic        irq_timer_o,
    output logic        irq_software_o
);

  localparam logic [15:0] REG_MSIP        = 16'h0000;
  localparam logic [15:0] REG_MTIMECMP_LO = 16'h4000;
  localparam logic [15:0] REG_MTIMECMP_HI = 16'h4004;
  localparam logic [15:0] REG_MTIME_LO    = 16'hBFF8;
  localparam logic [15:0] REG_MTIME_HI    = 16'hBFFC;

  logic [63:0] mtime, mtimecmp;

  always_comb begin
    pslverr_o = 1'b0;
    prdata_o  = '0;
    case (paddr_i)
      REG_MSIP:        prdata_o = {31'b0, irq_software_o};
      REG_MTIMECMP_LO: prdata_o = mtimecmp[31:0];
      REG_MTIMECMP_HI: prdata_o = mtimecmp[63:32];
      REG_MTIME_LO:    prdata_o = mtime[31:0];
      REG_MTIME_HI:    prdata_o = mtime[63:32];
      default:         pslverr_o = 1'b1;
    endcase
  end

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      mtime          <= '0;
      mtimecmp       <= '1;  // no interrupt until software sets a deadline
      irq_software_o <= 1'b0;
      irq_timer_o    <= 1'b0;
    end else begin
      mtime <= mtime + 64'd1;
      if (psel_i && penable_i && pwrite_i) begin
        case (paddr_i)
          REG_MSIP:        irq_software_o  <= pwdata_i[0];
          REG_MTIMECMP_LO: mtimecmp[31:0]  <= pwdata_i;
          REG_MTIMECMP_HI: mtimecmp[63:32] <= pwdata_i;
          REG_MTIME_LO:    mtime           <= {mtime[63:32], pwdata_i};
          REG_MTIME_HI:    mtime           <= {pwdata_i, mtime[31:0]};
          default: ;
        endcase
      end
      // Registered, because a 64-bit comparison should not end in the core's
      // interrupt logic. The interrupt follows the comparison by one cycle.
      irq_timer_o <= mtime >= mtimecmp;
    end
  end

endmodule
