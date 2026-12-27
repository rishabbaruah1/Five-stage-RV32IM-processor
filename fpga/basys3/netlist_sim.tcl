# Runs the built-in self-test on the netlist from build.tcl, using the Vivado
# simulator. The build must have used PROGRAM=selftest.
#
#   vivado -mode batch -source fpga/basys3/netlist_sim.tcl

set root [file normalize [file join [file dirname [info script]] ../..]]
cd [file join $root build/fpga]

exec xvlog -sv -d NETLIST [file join $root tb/lib/tb_pkg.sv] [file join $root tb/lib/uart_model.sv] \
    [file join $root tb/fpga/basys3_tb.sv] >@ stdout
exec xvlog netlist_funcsim.v >@ stdout
exec xvlog [file join $::env(XILINX_VIVADO) data/verilog/src/glbl.v] >@ stdout
exec xelab -timescale 1ns/1ps -L unisims_ver basys3_tb glbl -s netlist >@ stdout
exec xsim netlist -runall -testplusarg case=selftest -testplusarg id=NETLIST-01 \
    -log netlist_sim.log >@ stdout
