current_design rv32_core
create_clock -name core -period 40 [get_ports clk_i]
set_clock_uncertainty 0.25 [get_clocks core]
set_input_delay 4 -clock core [all_inputs -no_clock]
set_output_delay 4 -clock core [all_outputs]
set_load 0.02 [all_outputs]
set_input_transition 0.2 [all_inputs -no_clock]
