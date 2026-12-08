# =============================================================================
# Timing constraints - pulse_oximeter_coprocessor (SkyWater 130 nm)
# Clock: 50 MHz (20 ns). A pulse oximeter samples at only a few hundred Hz,
# so this is a generous target; reduce CLOCK_PERIOD to find the real Fmax.
# =============================================================================
set CLOCK_PERIOD 20.0

create_clock -name clk -period $CLOCK_PERIOD [get_ports clk]
set_clock_uncertainty 0.25 [get_clocks clk]
set_clock_transition  0.15 [get_clocks clk]

# Inputs arrive 20 % into the cycle; outputs must be ready 20 % before its end
set io_delay [expr {$CLOCK_PERIOD * 0.2}]
set_input_delay  $io_delay -clock clk [get_ports {sample_valid red_ac_in[*] ir_dc_in[*]}]
set_output_delay $io_delay -clock clk [get_ports {mult_result[*] accumulated_pulse[*]}]

# Asynchronous reset is not a timed data path
set_false_path -from [get_ports reset_n]

# Realistic drive and load
set_driving_cell -lib_cell sky130_fd_sc_hd__inv_2 -pin Y [get_ports {sample_valid red_ac_in[*] ir_dc_in[*] reset_n}]
set_load 0.0334 [all_outputs]
