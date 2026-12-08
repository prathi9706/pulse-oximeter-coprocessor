# =============================================================================
# sta_sky130.tcl - OpenSTA timing and power on the Yosys gate-level netlist
# Run from the project folder AFTER synthesis:   sta sta/sta_sky130.tcl
# =============================================================================
if {[info exists ::env(LIB)]} {
    set lib $::env(LIB)
} else {
    set lib "$::env(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"
}

read_liberty $lib
read_verilog results/pulse_oximeter_coprocessor_netlist.v
link_design  pulse_oximeter_coprocessor
read_sdc     constraints/pulse_oximeter_coprocessor.sdc

file mkdir reports

# ---------------- Timing ----------------
report_checks -path_delay max -fields {slew cap input_pins} -digits 3 > reports/timing_setup.rpt
report_checks -path_delay min -fields {slew cap input_pins} -digits 3 > reports/timing_hold.rpt
report_check_types -max_slew -max_capacitance -max_fanout -violators > reports/timing_drv.rpt

puts "==================== TIMING SUMMARY ===================="
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min

# ---------------- Power ----------------
# Default switching activity: 20 % toggle rate on the data inputs.
set_power_activity -input -activity 0.2
report_power > reports/power.rpt
puts "==================== POWER ============================="
report_power

puts "\nReports written to reports/timing_setup.rpt, timing_hold.rpt, timing_drv.rpt, power.rpt"
exit
