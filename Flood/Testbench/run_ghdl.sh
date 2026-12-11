#!/usr/bin/env bash
# Compile and run the flood testbench with GHDL (VHDL-2008). Run from anywhere.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p work
ghdl -a --std=08 --workdir=work ../VHDL/flood_ai.vhdl tb_flood.vhdl
ghdl -e --std=08 --workdir=work tb_flood
ghdl -r --std=08 --workdir=work tb_flood --stop-time=1ms
