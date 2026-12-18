# Wildfire Testbench

Status: **Completed** (12-feature core and Wishbone peripheral simulations passed in GHDL with 0 mismatches/errors)

This folder contains the VHDL-2008 testbenches used to verify the 12-feature wildfire decision-tree inference core (`wildfire_ai.vhdl`) and Wishbone classic slave peripheral (`environmental_ai_peripheral.vhdl`) in GHDL.

## How Each Requirement Is Covered
- **VHDL testbench files:**
  - `tb_wildfire.vhdl`: Drives 12 quantized `uint16` input vectors (`in0..in11`) into `wildfire_ai` and checks binary `risk` (`"00"` = Non-Critical, `"01"` = Critical) against `expected_risk`.
  - `tb_environmental_ai_peripheral.vhdl`: Simulates Wishbone classic master transfers (`wb_write` and `wb_read` procedures), selects Wildfire (`REG_HAZARD_SELECT = 2` at `0x08`), writes `REG_INPUT_0..11` (`0x10..0x3C`), starts inference via `REG_CONTROL` (`0x00`), polls `REG_STATUS` (`0x04`) for `DONE`, and reads `REG_RESULT` (`0x40`).
- **GHDL simulation files:** Executed using GHDL with `--std=08` (`ghdl -a`, `ghdl -e`, `ghdl -r`) and optional `.ghw` waveform output (`wave.ghw`, `wb_wave.ghw`). Temporary simulation artifacts (`.cf`, binaries, `.ghw`) are excluded from version control.
- **Test cases:**
  - 272 quantized test rows from `test_vectors.csv` (`doy_cos`/`doy_sin` scaled by `round((val + 1.0) * 1000)`, `temp_c` scaled by `round((val + 50.0) * 100)`, and the other 9 features scaled by `round(val * 100)`) tested on `tb_wildfire`.
  - 25 test vectors exercised through full Wishbone bus handshakes (`wb_cyc_i`, `wb_stb_i`, `wb_we_i`, `wb_ack_o`) on `tb_environmental_ai_peripheral`.
- **Verification results:**
  - `tb_wildfire`: **272 vectors tested, 0 mismatches** (`simulation stopped @10915ns`).
  - `tb_environmental_ai_peripheral`: **25 vectors tested, 0 errors** (`simulation stopped @11325ns`).

## Running in GHDL (VHDL-2008)
Make sure the CSV path inside the testbenches matches your working directory when running simulation:

```bash
ghdl -a --std=08 ../VHDL/wildfire_ai.vhdl tb_wildfire.vhdl
ghdl -e --std=08 tb_wildfire
ghdl -r --std=08 tb_wildfire --wave=wave.ghw

ghdl -a --std=08 ../VHDL/wildfire_ai.vhdl ../VHDL/environmental_ai_peripheral.vhdl tb_environmental_ai_peripheral.vhdl
ghdl -e --std=08 tb_environmental_ai_peripheral
ghdl -r --std=08 tb_environmental_ai_peripheral --wave=wb_wave.ghw
