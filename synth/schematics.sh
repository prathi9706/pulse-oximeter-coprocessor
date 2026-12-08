#!/bin/bash
# Draws one schematic per module into reports/schem_<module>.svg
# Run from the pulse_ox folder:   bash synth/schematics.sh
cd "$(dirname "$0")/.."
mkdir -p reports
SRC="src/icg_operand_isolation.v src/wallace_tree_multiplier.v src/carry_save_accumulator.v src/pulse_oximeter_coprocessor.v"
for m in pulse_oximeter_coprocessor icg_operand_isolation carry_save_accumulator csa_full_adder pulse_full_adder; do
    echo "Drawing $m ..."
    yosys -q -p "read_verilog $SRC; hierarchy -top $m; proc; opt_clean; show -format svg -prefix reports/schem_$m -notitle -stretch $m"
done
echo "Done:"
ls -1 reports/schem_*.svg
