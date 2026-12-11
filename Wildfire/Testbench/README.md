# Wildfire Testbench

Status: **Completed** (Core and Wishbone peripheral simulations passed in GHDL with 0 mismatches/errors)

This folder contains the VHDL-2008 testbenches used to verify the wildfire decision-tree inference core (`wildfire_ai.vhdl`) and Wishbone slave peripheral (`environmental_ai_peripheral.vhdl`) in GHDL.

## How Each Requirement Is Covered
- **VHDL testbench files:**
  - `tb_wildfire.vhdl`: Drives quantized input vectors (`in0..in5`) into `wildfire_ai` and checks `risk` against `expected_risk`.
  - `tb_environmental_ai_peripheral.vhdl`: Simulates Wishbone classic master transfers (`wb_write` and `wb_read` procedures), selects Wildfire (`HAZARD_SELECT = 2`), writes `REG_INPUT_0..5`, starts inference via `REG_CONTROL`, polls `REG_STATUS` for `DONE`, and reads `REG_RESULT`.
- **GHDL simulation files:** Executed using GHDL with `--std=08` (`ghdl -a`, `ghdl -e`, `ghdl -r`) and optional `.ghw` waveform output (`wave.ghw`, `wb_wave.ghw`). Temporary simulation artifacts (`.cf`, binaries, `.ghw`) are excluded from version control.
- **Test cases:**
  - `275` quantized test rows from `test_vectors.csv` (`uint16` features scaled by `× 100`, with `+50` offset on `temp_c`) tested on `tb_wildfire`.
  - `25` test vectors exercised through full Wishbone bus handshakes (`wb_cyc_i`, `wb_stb_i`, `wb_we_i`, `wb_ack_o`) on `tb_environmental_ai_peripheral`.
- **Verification results:**
  - `tb_wildfire`: **275 vectors tested, 0 mismatches** (`simulation stopped @8285ns`).
  - `tb_environmental_ai_peripheral`: **25 vectors tested, 0 errors** (`simulation stopped @6825ns`).

## Running in GHDL (VHDL-2008)
Make sure the CSV path inside the testbenches matches your working directory when running simulation:

```bash
ghdl -a --std=08 ../VHDL/wildfire_ai.vhdl tb_wildfire.vhdl
ghdl -e --std=08 tb_wildfire
ghdl -r --std=08 tb_wildfire --wave=wave.ghw

ghdl -a --std=08 ../VHDL/wildfire_ai.vhdl ../VHDL/environmental_ai_peripheral.vhdl tb_environmental_ai_peripheral.vhdl
ghdl -e --std=08 tb_environmental_ai_peripheral
ghdl -r --std=08 tb_environmental_ai_peripheral --wave=wb_wave.ghw
