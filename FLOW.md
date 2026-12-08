# Pulse Oximeter Coprocessor — Open-Source Flow (SkyWater 130 nm)

Folder layout:

    pulse_ox/
    ├── src/          4 RTL source files (Rev 0.02)
    ├── tb/           4 self-checking testbenches
    ├── constraints/  timing constraints (SDC, 50 MHz)
    ├── synth/        Yosys synthesis script
    ├── sta/          OpenSTA timing + power script
    ├── config.json   LibreLane / OpenLane 2 RTL-to-GDS configuration
    └── run_sim.sh    runs all testbenches

All commands are run inside the IIC-OSIC-TOOLS terminal, from the pulse_ox folder.

1. Copy this folder to  C:\Users\<you>\eda\designs\pulse_ox  (Linux: ~/eda/designs/pulse_ox)
2. Start the container (start_vnc.bat), open http://localhost, open a terminal
3. cd /foss/designs/pulse_ox && sak-pdk sky130A
4. Simulation ............ bash run_sim.sh
5. Waveforms ............. gtkwave sim/tb_pulse_oximeter_coprocessor.vcd &
6. Synthesis + area ...... yosys -c synth/synth_sky130.tcl
7. Schematics ............ netlistsvg results/schem_pulse_oximeter_coprocessor.json -o reports/top.svg
8. Timing + power ........ sta sta/sta_sky130.tcl
9. Full layout ........... librelane config.json      (or: openlane config.json)
10. View layout .......... librelane --last-run --flow OpenInKLayout config.json

If you change the clock, edit BOTH constraints/pulse_oximeter_coprocessor.sdc and config.json.
If a script fails with  $'\r': command not found , run:  sed -i 's/\r$//' run_sim.sh

Waveforms with signals pre-loaded (after bash run_sim.sh):
    gtkwave sim/tb_pulse_oximeter_coprocessor.vcd waves/tb_pulse_oximeter_coprocessor.gtkw &
    (same pattern for the other three testbenches)
