// Unit tests for the ALU (suite U-ALU).
//
// Expected values in the directed tests are constants worked out by hand, not
// computed, so a misunderstanding cannot appear in both the design and the test.
module alu_tb;
  import tb_pkg::*;
  import rv32_pkg::*;

  localparam time SETTLE = 1ns;  // lets combinational outputs update
  localparam int unsigned RANDOM_VECTORS = 2000;

  // Boundary values: zero, one, largest and smallest signed, and minus one.
  localparam logic [31:0] MAX_POS = 32'h7FFF_FFFF;
  localparam logic [31:0] MIN_NEG = 32'h8000_0000;
  localparam logic [31:0] NEG_ONE = 32'hFFFF_FFFF;

  alu_op_e         op;
  logic [XLEN-1:0] a, b, result;
  logic            eq, lt, ltu;

  alu dut (
      .op_i(op),
      .a_i(a),
      .b_i(b),
      .result_o(result),
      .eq_o(eq),
      .lt_o(lt),
      .ltu_o(ltu)
  );

  task automatic apply(input alu_op_e op_value, input logic [31:0] a_value,
                       input logic [31:0] b_value);
    op = op_value;
    a  = a_value;
    b  = b_value;
    #SETTLE;
  endtask

  task automatic check_op(input alu_op_e op_value, input logic [31:0] a_value,
                          input logic [31:0] b_value, input logic [31:0] want);
    apply(op_value, a_value, b_value);
    check_eq($sformatf("%s a=0x%08x b=0x%08x", op_value.name(), a_value, b_value), result, want);
  endtask

  task automatic test_add();
    check_op(ALU_ADD, 32'd1, 32'd2, 32'd3);
    check_op(ALU_ADD, 32'h1234_5678, 32'h1111_1111, 32'h2345_6789);
    check_op(ALU_ADD, NEG_ONE, 32'd1, 32'd0);
    check_op(ALU_ADD, MAX_POS, 32'd1, MIN_NEG);
    check_op(ALU_ADD, MIN_NEG, MIN_NEG, 32'd0);
    check_op(ALU_ADD, 32'h0000_FFFF, 32'd1, 32'h0001_0000);
  endtask

  task automatic test_sub();
    check_op(ALU_SUB, 32'd5, 32'd3, 32'd2);
    check_op(ALU_SUB, 32'd3, 32'd5, 32'hFFFF_FFFE);
    check_op(ALU_SUB, 32'd0, 32'd1, NEG_ONE);
    check_op(ALU_SUB, MIN_NEG, 32'd1, MAX_POS);
    check_op(ALU_SUB, 32'hCAFE_F00D, 32'hCAFE_F00D, 32'd0);
    check_op(ALU_SUB, 32'd0, MIN_NEG, MIN_NEG);
  endtask

  task automatic test_and();
    check_op(ALU_AND, 32'hFF00_FF00, 32'h0FF0_0FF0, 32'h0F00_0F00);
    check_op(ALU_AND, 32'hA5A5_A5A5, NEG_ONE, 32'hA5A5_A5A5);
    check_op(ALU_AND, 32'hA5A5_A5A5, 32'h5A5A_5A5A, 32'd0);
  endtask

  task automatic test_or();
    check_op(ALU_OR, 32'hFF00_FF00, 32'h0FF0_0FF0, 32'hFFF0_FFF0);
    check_op(ALU_OR, 32'hA5A5_A5A5, 32'd0, 32'hA5A5_A5A5);
    check_op(ALU_OR, 32'hA5A5_A5A5, 32'h5A5A_5A5A, NEG_ONE);
  endtask

  task automatic test_xor();
    check_op(ALU_XOR, 32'hFF00_FF00, 32'h0FF0_0FF0, 32'hF0F0_F0F0);
    check_op(ALU_XOR, 32'hA5A5_A5A5, NEG_ONE, 32'h5A5A_5A5A);
    check_op(ALU_XOR, 32'hCAFE_F00D, 32'hCAFE_F00D, 32'd0);
  endtask

  task automatic test_sll();
    logic [31:0] want = 32'd1;
    for (int unsigned amount = 0; amount < 32; amount++) begin
      check_op(ALU_SLL, 32'd1, amount, want);
      want = want + want;
    end
    check_op(ALU_SLL, 32'h89AB_CDEF, 32'd4, 32'h9ABC_DEF0);
    check_op(ALU_SLL, 32'h89AB_CDEF, 32'd32, 32'h89AB_CDEF);
    check_op(ALU_SLL, 32'h89AB_CDEF, 32'hFFFF_FFE4, 32'h9ABC_DEF0);
  endtask

  task automatic test_srl();
    check_op(ALU_SRL, MIN_NEG, 32'd0, MIN_NEG);
    check_op(ALU_SRL, MIN_NEG, 32'd1, 32'h4000_0000);
    check_op(ALU_SRL, MIN_NEG, 32'd4, 32'h0800_0000);
    check_op(ALU_SRL, MIN_NEG, 32'd31, 32'd1);
    check_op(ALU_SRL, 32'h89AB_CDEF, 32'd16, 32'h0000_89AB);
    check_op(ALU_SRL, 32'h89AB_CDEF, 32'd32, 32'h89AB_CDEF);
    check_op(ALU_SRL, 32'h89AB_CDEF, 32'hFFFF_FFE4, 32'h089A_BCDE);
  endtask

  task automatic test_sra();
    check_op(ALU_SRA, MIN_NEG, 32'd0, MIN_NEG);
    check_op(ALU_SRA, MIN_NEG, 32'd1, 32'hC000_0000);
    check_op(ALU_SRA, MIN_NEG, 32'd4, 32'hF800_0000);
    check_op(ALU_SRA, MIN_NEG, 32'd31, NEG_ONE);
    check_op(ALU_SRA, MAX_POS, 32'd4, 32'h07FF_FFFF);
    check_op(ALU_SRA, 32'h89AB_CDEF, 32'd16, 32'hFFFF_89AB);
    check_op(ALU_SRA, 32'h89AB_CDEF, 32'd32, 32'h89AB_CDEF);
    check_op(ALU_SRA, 32'h89AB_CDEF, 32'hFFFF_FFE4, 32'hF89A_BCDE);
  endtask

  // The last two pairs overflow a 32-bit subtraction.
  task automatic test_slt();
    check_op(ALU_SLT, 32'd1, 32'd2, 32'd1);
    check_op(ALU_SLT, 32'd2, 32'd1, 32'd0);
    check_op(ALU_SLT, 32'd7, 32'd7, 32'd0);
    check_op(ALU_SLT, NEG_ONE, 32'd1, 32'd1);
    check_op(ALU_SLT, 32'd1, NEG_ONE, 32'd0);
    check_op(ALU_SLT, 32'hFFFF_FFFB, 32'hFFFF_FFFD, 32'd1);
    check_op(ALU_SLT, MIN_NEG, MAX_POS, 32'd1);
    check_op(ALU_SLT, MAX_POS, MIN_NEG, 32'd0);
  endtask

  task automatic test_sltu();
    check_op(ALU_SLTU, 32'd1, 32'd2, 32'd1);
    check_op(ALU_SLTU, 32'd2, 32'd1, 32'd0);
    check_op(ALU_SLTU, NEG_ONE, NEG_ONE, 32'd0);
    check_op(ALU_SLTU, 32'd1, NEG_ONE, 32'd1);
    check_op(ALU_SLTU, NEG_ONE, 32'd1, 32'd0);
    check_op(ALU_SLTU, MAX_POS, MIN_NEG, 32'd1);
    check_op(ALU_SLTU, MIN_NEG, MAX_POS, 32'd0);
  endtask

  // The flags describe a and b only, so each pair is repeated for every op.
  task automatic check_flags(input logic [31:0] a_value, input logic [31:0] b_value,
                             input logic want_eq, input logic want_lt, input logic want_ltu);
    alu_op_e op_value;
    op_value = op_value.first();
    for (int unsigned i = 0; i < 32'(op_value.num()); i++) begin
      string what;
      apply(op_value, a_value, b_value);
      what = $sformatf("%s a=0x%08x b=0x%08x", op_value.name(), a_value, b_value);
      check_eq({what, " eq_o"}, 32'(eq), 32'(want_eq));
      check_eq({what, " lt_o"}, 32'(lt), 32'(want_lt));
      check_eq({what, " ltu_o"}, 32'(ltu), 32'(want_ltu));
      op_value = op_value.next();
    end
  endtask

  task automatic test_flags();
    check_flags(32'd0, 32'd0, 1'b1, 1'b0, 1'b0);
    check_flags(MIN_NEG, MIN_NEG, 1'b1, 1'b0, 1'b0);
    check_flags(32'd1, 32'd2, 1'b0, 1'b1, 1'b1);
    check_flags(NEG_ONE, 32'd1, 1'b0, 1'b1, 1'b0);
    check_flags(32'd1, NEG_ONE, 1'b0, 1'b0, 1'b1);
    check_flags(MIN_NEG, MAX_POS, 1'b0, 1'b1, 1'b0);
    check_flags(MAX_POS, MIN_NEG, 1'b0, 1'b0, 1'b1);
  endtask

  // Reference model for random vectors. It is deliberately slow and unlike
  // hardware: 64-bit arithmetic, and shifts that move one bit at a time.
  function automatic logic [31:0] model(input alu_op_e op_value, input logic [31:0] x,
                                        input logic [31:0] y);
    longint signed   sx, sy;
    longint unsigned ux, uy;
    logic [31:0]     value;
    ux = 64'(x);
    uy = 64'(y);
    sx = (x >= MIN_NEG) ? longint'(ux) - 64'sh1_0000_0000 : longint'(ux);
    sy = (y >= MIN_NEG) ? longint'(uy) - 64'sh1_0000_0000 : longint'(uy);
    value = x;
    case (op_value)
      ALU_ADD:  value = 32'(ux + uy);
      ALU_SUB:  value = 32'(ux + 64'h1_0000_0000 - uy);
      ALU_SLT:  value = (sx < sy) ? 32'd1 : 32'd0;
      ALU_SLTU: value = (ux < uy) ? 32'd1 : 32'd0;
      ALU_AND:  foreach (value[i]) value[i] = (x[i] && y[i]);
      ALU_OR:   foreach (value[i]) value[i] = (x[i] || y[i]);
      ALU_XOR:  foreach (value[i]) value[i] = (x[i] != y[i]);
      ALU_SLL:  repeat (y % 32) value = {value[30:0], 1'b0};
      ALU_SRL:  repeat (y % 32) value = {1'b0, value[31:1]};
      ALU_SRA:  repeat (y % 32) value = {value[31], value[31:1]};
      default:  value = 'x;
    endcase
    return value;
  endfunction

  // Half of the operands are boundary values, which uniform random numbers
  // would almost never produce.
  function automatic logic [31:0] random_operand();
    case ($urandom_range(9))
      0:       return 32'd0;
      1:       return 32'd1;
      2:       return MAX_POS;
      3:       return MIN_NEG;
      4:       return NEG_ONE;
      default: return $urandom;
    endcase
  endfunction

  task automatic test_random();
    alu_op_e     op_value;
    logic [31:0] x, y;
    repeat (RANDOM_VECTORS) begin
      op_value = op_value.first();
      repeat ($urandom_range(op_value.num() - 1)) op_value = op_value.next();
      x = random_operand();
      y = random_operand();
      check_op(op_value, x, y, model(op_value, x, y));
    end
  endtask

  string case_name;
  initial begin
    start_wave();
    if (!$value$plusargs("case=%s", case_name)) case_name = "";
    case (case_name)
      "add":     test_add();
      "sub":     test_sub();
      "and":     test_and();
      "or":      test_or();
      "xor":     test_xor();
      "sll":     test_sll();
      "srl":     test_srl();
      "sra":     test_sra();
      "slt":     test_slt();
      "sltu":    test_sltu();
      "flags":   test_flags();
      "random":  test_random();
      default:   $fatal(1, "unknown +case=%s", case_name);
    endcase
    finish_test(0);  // combinational: no clock
  end

endmodule
