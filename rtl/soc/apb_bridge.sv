// Converts one core data request into one APB transfer.
//
// All APB outputs and the reply are registered, so the peripherals are isolated
// from the core's timing paths. A transfer takes four cycles, plus any cycles
// for which the peripheral holds pready_i low.
module apb_bridge #(
    parameter int unsigned SLAVES = 5
) (
    input  logic                      clk_i,
    input  logic                      rst_i,
    // Core side, with the request held until ready_o
    input  logic                      req_i,
    input  logic [$clog2(SLAVES)-1:0] slave_i,
    input  logic                      we_i,
    input  logic [3:0]                be_i,
    input  logic [15:0]               addr_i,
    input  logic [31:0]               wdata_i,
    output logic                      ready_o,
    output logic                      err_o,
    output logic [31:0]               rdata_o,
    // APB
    output logic [SLAVES-1:0]         psel_o,
    output logic                      penable_o,
    output logic                      pwrite_o,
    output logic [15:0]               paddr_o,
    output logic [31:0]               pwdata_o,
    input  logic [SLAVES-1:0]         pready_i,
    input  logic [SLAVES-1:0]         pslverr_i,
    input  logic [31:0]               prdata_i[SLAVES]
);

  typedef enum logic [1:0] { IDLE, SETUP, ACCESS, REPLY } state_e;
  state_e state;
  logic [$clog2(SLAVES)-1:0] slave;

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      state     <= IDLE;
      psel_o    <= '0;
      penable_o <= 1'b0;
      ready_o   <= 1'b0;
      err_o     <= 1'b0;
    end else begin
      case (state)
        IDLE: begin
          // Captured in any case, so that only psel_o depends on the late req_i.
          slave    <= slave_i;
          pwrite_o <= we_i;
          paddr_o  <= addr_i;
          pwdata_o <= wdata_i;
          if (req_i) begin
            if (be_i != 4'b1111) begin
              // Peripheral registers accept only whole words.
              ready_o <= 1'b1;
              err_o   <= 1'b1;
              state   <= REPLY;
            end else begin
              psel_o <= SLAVES'(1) << slave_i;
              state  <= SETUP;
            end
          end
        end
        SETUP: begin
          penable_o <= 1'b1;
          state     <= ACCESS;
        end
        ACCESS: begin
          if (pready_i[slave]) begin
            psel_o    <= '0;
            penable_o <= 1'b0;
            rdata_o   <= prdata_i[slave];
            err_o     <= pslverr_i[slave];
            ready_o   <= 1'b1;
            state     <= REPLY;
          end
        end
        default: begin  // REPLY
          ready_o <= 1'b0;
          err_o   <= 1'b0;
          state   <= IDLE;
        end
      endcase
    end
  end

endmodule
