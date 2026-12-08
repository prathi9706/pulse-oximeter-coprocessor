#!/bin/bash
# =============================================================================
# run_sim.sh - compile and run all four testbenches with Icarus Verilog.
# Run from the project folder:   bash run_sim.sh
# Options:  FULL_VCD=1 bash run_sim.sh   -> dump every internal multiplier net
# Output :  sim/<testbench>.log and sim/<testbench>.vcd
# =============================================================================
cd "$(dirname "$0")"
mkdir -p sim
EXTRA=""; [ -n "$FULL_VCD" ] && EXTRA="-DFULL_VCD"
FAILED=0

run_tb () {                       # $1 = testbench name, rest = source files
    local tb=$1; shift
    echo "================ $tb ================"
    if ! iverilog -g2005 -Wall $EXTRA -o sim/$tb.out tb/$tb.v "$@" 2> sim/$tb.compile.log; then
        cat sim/$tb.compile.log; echo "COMPILE ERROR"; FAILED=1; return
    fi
    ( cd sim && vvp -n $tb.out ) | tee sim/$tb.log | grep -E "PASS|FAIL|ALL"
    grep -q "ALL TESTS PASSED" sim/$tb.log || FAILED=1
}

run_tb tb_wallace_tree_multiplier    src/wallace_tree_multiplier.v
run_tb tb_icg_operand_isolation      src/icg_operand_isolation.v
run_tb tb_carry_save_accumulator     src/carry_save_accumulator.v
run_tb tb_pulse_oximeter_coprocessor src/pulse_oximeter_coprocessor.v src/icg_operand_isolation.v \
                                     src/wallace_tree_multiplier.v src/carry_save_accumulator.v

echo "======================================================"
if [ $FAILED -eq 0 ]; then echo "SUMMARY: all 4 testbenches PASSED"
else echo "SUMMARY: at least one testbench FAILED - see sim/*.log"; fi
echo "Waveforms: gtkwave sim/<testbench>.vcd &"
