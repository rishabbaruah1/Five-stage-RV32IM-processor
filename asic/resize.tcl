set plat $::env(ORFS)/flow/platforms/sky130hd
read_liberty $plat/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
set res $::env(ECO_HOME)/results/sky130hd/$::env(ECO_TOP)/base
read_db $res/5_2_route.odb
read_sdc $res/5_route.sdc
set_propagated_clock [all_clocks]
source $plat/setRC.tcl
set_routing_layers -signal met1-met5 -clock met3-met5
global_route -start_incremental
# Cell names are specific to this mapped design. Fail on a different mapping.
set block [ord::get_db_block]
set changes {

  _09488_ xor2_1 xor2_2
  _09479_ xor2_1 xor2_2
  _06410_ nor4_2 nor4_4
  _11911_ o21ai_0 o21ai_2
}
if {$::env(ECO_TOP) eq "soc_top"} {
  set changes {
    _12041_ nor2_1 nor2_2
    _14441_ mux2i_1 mux2i_2
    _15185_ nor3_1 nor3_2
    _23011_ nor3_1 nor3_2
  }
}
foreach {inst old master} $changes {
  set cell [$block findInst $inst]
  if {$cell eq "NULL" || [[$cell getMaster] getName] ne "sky130_fd_sc_hd__$old"} {
    error "Check mapped cell $inst before applying this ECO"
  }
  replace_cell $inst sky130_fd_sc_hd__$master
}
detailed_placement
check_placement -verbose
global_route -end_incremental
detailed_route -output_drc $::env(ECO_HOME)/drc.rpt -verbose 1
repair_antennas -iterations 3
check_antennas
if {![design_is_routed]} {error "unrouted"}
write_db $res/5_2_route.odb
