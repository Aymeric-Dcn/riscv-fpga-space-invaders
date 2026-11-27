#!/usr/bin/env bash
# Analyses every VHDL file of the design with GHDL, runs the testbenches and records the
# waveforms and frames used by the README. Run from anywhere; outputs go to sim/out/.
#   sim/run.sh            all testbenches
#   sim/run.sh --quick    skip the full-peripheral frames (about a minute each)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/sim/out"
WORK="$OUT/work"
RTL="$ROOT/ICOBS_light/RTL"
GHDL_FLAGS=(--std=08 -fsynopsys --workdir="$WORK" -P"$WORK")

rm -rf "$OUT"
mkdir -p "$WORK"
cd "$ROOT"   # the ROM models open ICOBS_light/COE/sprites/*.coe relative to the repository root

echo "== Analysing the design"
ghdl -a "${GHDL_FLAGS[@]}" --work=amba3     "$RTL/LIB/amba3.vhd"
ghdl -a "${GHDL_FLAGS[@]}" --work=common    "$RTL/LIB/constants.vhd"
ghdl -a "${GHDL_FLAGS[@]}" --work=interface "$RTL/OBI/obi_lib.vhd"
find "$RTL" -name '*.vhd' ! -path '*/LIB/amba3.vhd' ! -path '*/LIB/constants.vhd' ! -name obi_lib.vhd \
    | sort | while read -r f; do ghdl -a "${GHDL_FLAGS[@]}" "$f"; done
echo "   $(find "$RTL" -name '*.vhd' | wc -l) VHDL files analysed"

echo "== Simulation models and testbenches"
for f in "$ROOT"/sim/models/*.vhd "$ROOT"/sim/tb/*.vhd; do
    ghdl -a "${GHDL_FLAGS[@]}" "$f"
done

run() {  # run <testbench> [ghdl run options...]
    local tb="$1"; shift
    ghdl -r "${GHDL_FLAGS[@]}" "$tb" --assert-level=error --ieee-asserts=disable-at-0 "$@"
}

run tb_hex7seg
run tb_vga_640_x_480
run tb_vga_basic_rom

echo "== Waveforms"
run tb_vga_640_x_480 --vcd="$OUT/vga_line.vcd" --stop-time=1040us >/dev/null 2>&1 || true
run tb_vga_basic_rom --vcd="$OUT/sprite_line.vcd" --stop-time=32us >/dev/null 2>&1 || true

if [[ "${1:-}" != "--quick" ]]; then
    echo "== Full VGA peripheral: one frame per scene"
    for scene in title gameplay gameover; do
        run tb_ahblite_vga -gSCENE="$scene" -gOUT_FILE="$OUT/frame_$scene.ppm"
    done
fi
echo "== All simulations passed"
