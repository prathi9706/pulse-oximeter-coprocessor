# =============================================================================
# synth_sky130.tcl  -  Yosys gate-level synthesis to SkyWater 130 nm (sky130_fd_sc_hd)
# Run inside IIC-OSIC-TOOLS from the project folder:   yosys -c synth/synth_sky130.tcl
#
# Produces (in reports/ and results/):
#   area_hierarchical.rpt  cell count + area (um^2) for EVERY module separately
#   area_flat.rpt          total cell count + area for the whole coprocessor
#   schem_<module>.json    RTL netlists for schematic drawing with netlistsvg
#   pulse_oximeter_coprocessor_netlist.v  gate-level netlist (for STA / power)
# =============================================================================

# ---- Liberty file (typical corner, 25 C, 1.80 V) ----
if {[info exists ::env(LIB)]} {
    set lib $::env(LIB)
} else {
    set lib "$::env(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"
}
puts "Using liberty: $lib"

set top pulse_oximeter_coprocessor
set src {src/icg_operand_isolation.v src/wallace_tree_multiplier.v
         src/carry_save_accumulator.v src/pulse_oximeter_coprocessor.v}

file mkdir reports results

# ---------------------------------------------------------------------------
# Pass 1: RTL-level netlist of each module (for report schematics)
#         results/schem_<module>.json  ->  draw with netlistsvg
# ---------------------------------------------------------------------------
foreach m {pulse_oximeter_coprocessor icg_operand_isolation carry_save_accumulator
           wallace_tree_multiplier csa_full_adder pulse_full_adder} {
    foreach f $src { yosys read_verilog -noautowire $f }
    yosys hierarchy -check -top $m
    yosys proc
    yosys opt_clean
    yosys write_json results/schem_$m.json
    yosys design -reset
}

# ---------------------------------------------------------------------------
# Pass 2: hierarchical mapping to standard cells (area per module)
# ---------------------------------------------------------------------------
yosys read_liberty -lib $lib
foreach f $src { yosys read_verilog -noautowire $f }
yosys hierarchy -check -top $top
yosys synth -top $top
yosys dfflibmap -liberty $lib
yosys abc -liberty $lib
yosys opt_clean
yosys tee -o reports/area_hierarchical.rpt stat -liberty $lib
yosys write_json results/mapped_hierarchy.json
yosys design -reset

# ---------------------------------------------------------------------------
# Pass 3: flattened mapping (whole-chip area + netlist for STA / power)
# ---------------------------------------------------------------------------
yosys read_liberty -lib $lib
foreach f $src { yosys read_verilog -noautowire $f }
yosys hierarchy -check -top $top
yosys synth -flatten -top $top
yosys dfflibmap -liberty $lib
yosys abc -liberty $lib
yosys setundef -zero
yosys hilomap -hicell sky130_fd_sc_hd__conb_1 HI -locell sky130_fd_sc_hd__conb_1 LO
yosys opt_clean -purge
yosys tee -o reports/area_flat.rpt stat -liberty $lib
yosys tee -o reports/check.rpt check
yosys write_verilog -noattr -noexpr -nohex results/${top}_netlist.v

puts "\nDone. See reports/area_hierarchical.rpt and reports/area_flat.rpt"
