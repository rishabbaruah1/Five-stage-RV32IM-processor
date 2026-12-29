// Machine-mode control and status registers, trap state and interrupt selection.
//
// Reads are combinational. Writes, traps and MRET take effect at the clock edge
// that ends the instruction, so the next instruction sees the new state.
module csr #(parameter bit HAS_M = 0) (
    input  logic              clk_i,
    input  logic              rst_i,
    // CSR instruction. illegal_o depends only on op_i, addr_i and write_i;
    // commit_i allows the write.
    input  rv32_pkg::csr_op_e op_i,
    input  logic [11:0]       addr_i,
    input  logic              write_i,    // the instruction writes, not only reads
    input  logic [31:0]       operand_i,
    input  logic              commit_i,
    output logic [31:0]       rdata_o,
    output logic              illegal_o,
    // Trap entry and return
    input  logic              trap_i,
    input  logic              trap_is_irq_i,
    input  logic [4:0]        trap_cause_i,
    input  logic [31:0]       trap_pc_i,
    input  logic [31:0]       trap_value_i,
    input  logic              mret_i,
    output logic [31:0]       mtvec_o,
    output logic [31:0]       mepc_o,
    // Interrupts
    input  logic              irq_external_i,
    input  logic              irq_software_i,
    input  logic              irq_timer_i,
    output logic              irq_o,        // an enabled interrupt should be taken
    output logic [4:0]        irq_cause_o,
    output logic              irq_wake_o,   // ends WFI, even if mstatus.MIE is 0
    // Counters
    input  logic              retire_i
);
  import rv32_pkg::*;

  // mstatus bit positions
  localparam int unsigned MIE_BIT = 3;
  localparam int unsigned MPIE_BIT = 7;
  localparam logic [31:0] MSTATUS_MPP_M = 32'h0000_1800;  // previous mode is always machine

  localparam logic [31:0] MISA_RV32I = HAS_M ? 32'h4000_1100 : 32'h4000_0100;
  localparam logic [31:0] IRQ_MASK = (32'd1 << IRQ_SOFTWARE) | (32'd1 << IRQ_TIMER) |
                                     (32'd1 << IRQ_EXTERNAL);

  logic        status_mie, status_mpie;
  logic [31:0] mie, mtvec, mscratch, mepc, mtval;
  logic        mcause_irq;
  logic [4:0]  mcause_code;
  logic [63:0] mcycle, minstret;

  logic [31:0] mip;
  always_comb begin
    mip               = '0;
    mip[IRQ_EXTERNAL] = irq_external_i;
    mip[IRQ_SOFTWARE] = irq_software_i;
    mip[IRQ_TIMER]    = irq_timer_i;
  end

  // ---- Read ------------------------------------------------------------------

  logic known;
  always_comb begin
    known   = 1'b1;
    rdata_o = '0;
    case (addr_i)
      CSR_MSTATUS: begin
        rdata_o           = MSTATUS_MPP_M;
        rdata_o[MIE_BIT]  = status_mie;
        rdata_o[MPIE_BIT] = status_mpie;
      end
      CSR_MISA:      rdata_o = MISA_RV32I;
      CSR_MIE:       rdata_o = mie;
      CSR_MTVEC:     rdata_o = mtvec;
      CSR_MSCRATCH:  rdata_o = mscratch;
      CSR_MEPC:      rdata_o = mepc;
      CSR_MCAUSE:    rdata_o = {mcause_irq, 26'b0, mcause_code};
      CSR_MTVAL:     rdata_o = mtval;
      CSR_MIP:       rdata_o = mip;
      CSR_MCYCLE:    rdata_o = mcycle[31:0];
      CSR_MCYCLEH:   rdata_o = mcycle[63:32];
      CSR_MINSTRET:  rdata_o = minstret[31:0];
      CSR_MINSTRETH: rdata_o = minstret[63:32];
      // Required by the specification, but allowed to be fixed at zero
      CSR_MSTATUSH, CSR_MCOUNTINHIBIT, CSR_MVENDORID, CSR_MARCHID, CSR_MIMPID, CSR_MHARTID,
      CSR_MCONFIGPTR: ;
      default: begin
        // Hardware performance counters 3 to 31 and their event selectors, also zero
        known = (addr_i[4:0] >= 5'd3) && (addr_i[11:5] inside {7'h58, 7'h5C, 7'h19});
      end
    endcase
  end

  // Address bits 11:10 = 11 mark a read-only register.
  assign illegal_o = (op_i != CSR_NONE) && (!known || (write_i && (addr_i[11:10] == 2'b11)));

  // ---- Write -----------------------------------------------------------------

  logic        write;
  logic [31:0] wdata;
  assign write = commit_i && write_i && (op_i != CSR_NONE) && !illegal_o;

  always_comb begin
    case (op_i)
      CSR_SET:   wdata = rdata_o | operand_i;
      CSR_CLEAR: wdata = rdata_o & ~operand_i;
      default:   wdata = operand_i;
    endcase
  end

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      status_mie  <= 1'b0;
      status_mpie <= 1'b0;
      mie         <= '0;
      mtvec       <= '0;
      mscratch    <= '0;
      mepc        <= '0;
      mcause_irq  <= 1'b0;
      mcause_code <= '0;
      mtval       <= '0;
      mcycle      <= '0;
      minstret    <= '0;
    end else begin
      mcycle <= mcycle + 64'd1;
      // As an enable instead of an addend: retire_i arrives too late for a 64-bit carry.
      if (retire_i) minstret <= minstret + 64'd1;

      if (trap_i) begin
        status_mie  <= 1'b0;
        status_mpie <= status_mie;
        mepc        <= trap_pc_i;
        mcause_irq  <= trap_is_irq_i;
        mcause_code <= trap_cause_i;
        mtval       <= trap_value_i;
      end else if (mret_i) begin
        status_mie  <= status_mpie;
        status_mpie <= 1'b1;
      end else if (write) begin
        case (addr_i)
          CSR_MSTATUS: begin
            status_mie  <= wdata[MIE_BIT];
            status_mpie <= wdata[MPIE_BIT];
          end
          CSR_MIE:      mie      <= wdata & IRQ_MASK;
          CSR_MTVEC:    mtvec    <= {wdata[31:2], 2'b00};  // direct mode only
          CSR_MSCRATCH: mscratch <= wdata;
          CSR_MEPC:     mepc     <= {wdata[31:2], 2'b00};
          CSR_MCAUSE: begin
            mcause_irq  <= wdata[31];
            mcause_code <= wdata[4:0];
          end
          CSR_MTVAL:     mtval <= wdata;
          // A written counter keeps exactly the written value for that cycle.
          CSR_MCYCLE:    mcycle   <= {mcycle[63:32], wdata};
          CSR_MCYCLEH:   mcycle   <= {wdata, mcycle[31:0]};
          CSR_MINSTRET:  minstret <= {minstret[63:32], wdata};
          CSR_MINSTRETH: minstret <= {wdata, minstret[31:0]};
          default: ;
        endcase
      end
    end
  end

  // ---- Interrupts ------------------------------------------------------------

  logic [31:0] pending;
  assign pending    = mip & mie;
  assign irq_wake_o = |pending;
  assign irq_o      = irq_wake_o && status_mie;

  // Priority order from the privileged specification
  always_comb begin
    if (pending[IRQ_EXTERNAL])      irq_cause_o = IRQ_EXTERNAL;
    else if (pending[IRQ_SOFTWARE]) irq_cause_o = IRQ_SOFTWARE;
    else                            irq_cause_o = IRQ_TIMER;
  end

  assign mtvec_o = mtvec;
  assign mepc_o  = mepc;

endmodule
