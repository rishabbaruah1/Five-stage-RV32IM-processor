// Load/store unit: places bytes on the right lanes, extends loaded values, and
// holds one bus request until it completes.
//
// Bus protocol: req_o and the address, data and byte enables stay stable until
// ready_i. The bus answers at least one cycle after the request starts, so
// every access takes two cycles or more. err_i is valid with ready_i.
//
// A misaligned access is reported in the same cycle and never reaches the bus.
module lsu (
    input  logic                clk_i,
    input  logic                rst_i,
    // Execute stage. All inputs stay stable until done_o.
    input  logic                load_i,
    input  logic                store_i,
    input  rv32_pkg::mem_size_e size_i,
    input  logic                unsigned_i,
    input  logic [31:0]         addr_i,
    input  logic [31:0]         wdata_i,
    output logic                misaligned_o,
    output logic                busy_o,        // a request was already sent
    output logic                done_o,
    output logic                err_o,         // valid with done_o
    output logic [31:0]         rdata_o,       // valid with done_o
    // Data bus
    output logic                req_o,
    output logic                we_o,
    output logic [3:0]          be_o,
    output logic [31:0]         addr_o,
    output logic [31:0]         wdata_o,
    input  logic                ready_i,
    input  logic                err_i,
    input  logic [31:0]         rdata_i
);
  import rv32_pkg::*;

  logic active;
  assign active = load_i || store_i;

  assign misaligned_o = active && (((size_i == SIZE_HALF) && addr_i[0]) ||
                                   ((size_i == SIZE_WORD) && (addr_i[1:0] != 2'b00)));

  assign req_o  = active && !misaligned_o;
  assign we_o   = store_i;
  assign addr_o = {addr_i[31:2], 2'b00};

  // Store data is repeated on every lane; the byte enables pick the right one.
  always_comb begin
    case (size_i)
      SIZE_BYTE: begin
        be_o    = 4'b0001 << addr_i[1:0];
        wdata_o = {4{wdata_i[7:0]}};
      end
      SIZE_HALF: begin
        be_o    = addr_i[1] ? 4'b1100 : 4'b0011;
        wdata_o = {2{wdata_i[15:0]}};
      end
      default: begin
        be_o    = 4'b1111;
        wdata_o = wdata_i;
      end
    endcase
  end

  // Once a request has been sent, an interrupt must wait for its reply. A
  // peripheral read can have side effects and cannot be repeated.
  always_ff @(posedge clk_i) begin
    if (rst_i) busy_o <= 1'b0;
    else       busy_o <= req_o && !ready_i;
  end

  assign done_o = req_o && ready_i;
  assign err_o  = err_i;

  logic [31:0] shifted;
  assign shifted = rdata_i >> {addr_i[1:0], 3'b000};

  always_comb begin
    case (size_i)
      SIZE_BYTE: rdata_o = {{24{!unsigned_i && shifted[7]}}, shifted[7:0]};
      SIZE_HALF: rdata_o = {{16{!unsigned_i && shifted[15]}}, shifted[15:0]};
      default:   rdata_o = shifted;
    endcase
  end

endmodule
