# Low-Power Pulse Oximeter Coprocessor

A gate-level Verilog multiply-accumulate coprocessor for the red_AC x IR_DC product used in pulse oximetry.

![Top level](images/01_top_level_rtl.png)

## Design
- 8x8 Wallace-tree multiplier
- 24-bit carry-save accumulator
- Clock gating and operand isolation
- Two-stage valid pipeline

## Verification
Four self-checking testbenches, including all 65,536 multiplier operand pairs. Simulation only; not fabricated.

## Run
    bash run_sim.sh

Needs Icarus Verilog. See [FLOW.md](FLOW.md) for the SkyWater 130 nm tool flow.

