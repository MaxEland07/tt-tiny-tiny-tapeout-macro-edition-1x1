#!/bin/sh
# Runs every formal check. Needs the OSS CAD Suite (sby, yosys) on the PATH and a sky130A PDK.
#
#   PDK_ROOT=/path/to/pdk ./run.sh                      properties, and the four macros against their sources
#   PDK_ROOT=/path/to/pdk ./run.sh path/to/tile.nl.v    the same, plus the tile's routed netlist against project.v
#
# The tile's netlist is not in the repository: the gds workflow makes it (runs/wokwi/final/nl/).
set -e
cd "$(dirname "$0")"
LIB="${PDK_ROOT:?set PDK_ROOT to the folder that holds sky130A}/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"

mkdir -p work
cp "$LIB" work/

# Synthesis named four flip-flops in the synth after the build machine's folder. Give them a fixed
# name (mel[0] to mel[3]) so the proof can refer to them. Nothing else in the netlist changes.
sed -E 's/\melody\$func\$[^ ]*\$result\[([0-9])\] /\mel[\1] /g' \
    ../src/macros/mode_synth/mode_synth.nl.v > work/mode_synth.named.nl.v

sby -f --prefix work/prop properties.sby

if [ -n "$1" ]; then
    cp "$1" work/tile.nl.v
    sby -f --prefix work/equiv equiv.sby
else
    sby -f --prefix work/equiv equiv.sby counter lfsr scanner synth
fi
