// Does not compile on purpose: the runner must report BUILD_ERROR.
module broken_syntax_tb;
  assign missing_signal = ;
endmodule
