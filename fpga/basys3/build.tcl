# Builds the bitstream and all reports without a Vivado project.
#
#   vivado -mode batch -source fpga/basys3/build.tcl
#
# Expects boot.mem and program.mem in build/fpga (make bitstream puts them there).
# Results go to the same folder. Run scripts/check_reports.py afterwards: this
# script writes a bitstream even if timing fails, but deletes it again.

set part  xc7a35tcpg236-1
set root  [file normalize [file join [file dirname [info script]] ../..]]
set out   [file join $root build/fpga]
set sources [split [string trim [read [set f [open [file join $root rtl/soc.f]]]]] "\n"]
close $f

cd $out
foreach source $sources {
    read_verilog -sv [file join $root $source]
}
read_verilog -sv [file join $root fpga/basys3/basys3_top.sv]
read_mem [list [file join $out boot.mem] [file join $out program.mem]]
read_xdc [file join $root fpga/basys3/basys3.xdc]

synth_design -top basys3_top -part $part -flatten_hierarchy rebuilt
write_checkpoint -force post_synth.dcp
report_utilization -file utilization_synth.rpt
write_verilog -force -mode funcsim netlist_funcsim.v

opt_design
place_design
phys_opt_design
route_design
write_checkpoint -force post_route.dcp

report_timing_summary -delay_type min_max -report_unconstrained -check_timing_verbose \
    -max_paths 10 -file timing_summary.rpt
report_timing -delay_type max -max_paths 5 -path_type full_clock_expanded -file critical_paths.rpt
report_utilization -file utilization.rpt
report_utilization -hierarchical -file utilization_hierarchical.rpt
report_cdc -details -file cdc.rpt
report_drc -file drc.rpt
report_methodology -file methodology.rpt
report_clocks -file clocks.rpt
report_power -file power.rpt

write_bitstream -force basys3_top.bit
set setup [get_property SLACK [get_timing_paths -delay_type max]]
set hold  [get_property SLACK [get_timing_paths -delay_type min]]
puts "Worst setup slack: $setup ns, worst hold slack: $hold ns"
if {$setup < 0 || $hold < 0} {
    file delete basys3_top.bit
    puts "ERROR: timing is not met, so the bitstream was deleted"
    exit 1
}
