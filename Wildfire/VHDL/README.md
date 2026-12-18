# Wildfire VHDL Implementation

Status: **Completed** (12-feature Decision-tree RTL core and Wishbone peripheral verified in GHDL)

This folder contains the synthesizable VHDL-2008 implementation of the trained wildfire risk classification model (`DecisionTreeClassifier`, `max_depth=5`, `min_samples_leaf=10`) and its Wishbone classic slave peripheral for integration with MicroWatt on the Arty A7-100T FPGA.

## How Each Requirement Is Covered
- **Trained wildfire model implementation:** Implemented in `wildfire_ai.vhdl` as decision-tree branching logic over 12 quantized inputs (`in0..in11` as `unsigned(15 downto 0)`), producing a binary 2-bit risk output (`risk` as `unsigned(1 downto 0)`: `"00"` = Non-Critical, `"01"` = Critical).
- **VHDL source files:**
  - `wildfire_ai.vhdl`: Core decision-tree inference module (`clk`, `rst`, `start`, `in0..in11`, `risk`, `done`).
  - `environmental_ai_peripheral.vhdl`: 32-bit Wishbone classic slave (`wb_cyc_i`, `wb_stb_i`, `wb_we_i`, `wb_ack_o`) driving `wildfire_ai` with `HAZARD_SELECT = 2` (Wildfire).
- **FPGA inference logic:** Uses a clean 2-cycle registered flow—inputs are captured into `in_reg` when `start = '1'`, and the settled combinational tree result is registered into `risk_reg` with `done = '1'` on the following rising clock edge.
- **Model parameters:** All split thresholds from the trained scikit-learn decision tree are baked as fixed-point `uint16` integer constants (`round((val + 1.0) * 1000)` for `doy_cos`/`doy_sin`, `round((val + 50.0) * 100)` for `temp_c`, and `round(val * 100)` for the remaining 9 features), verified with **0 float-vs-quantized mismatches** across all 1,811 rows (`train_12`: 1,267, `val_12`: 272, `test_12`: 272).

## Wishbone Register Map (Byte Offsets)
| Offset | Register | Description |
| :--- | :--- | :--- |
| `0x00` | `REG_CONTROL` | Write bit `0 = 1` to clear `done` and pulse `start` |
| `0x04` | `REG_STATUS` | Bit `0 = DONE`; write `1` to bit `0` to clear |
| `0x08` | `REG_HAZARD_SELECT` | `0` = Pollution, `1` = Flood, `2` = Wildfire |
| `0x10` | `REG_INPUT_0` (`in0`) | `doy_cos` — `round((val + 1.0) * 1000)` |
| `0x14` | `REG_INPUT_1` (`in1`) | `doy_sin` — `round((val + 1.0) * 1000)` |
| `0x18` | `REG_INPUT_2` (`in2`) | `hotspots_14d_mean` — `round(val * 100)` |
| `0x1C` | `REG_INPUT_3` (`in3`) | `hotspots_3d_mean` — `round(val * 100)` |
| `0x20` | `REG_INPUT_4` (`in4`) | `hotspots_lag1` — `round(val * 100)` |
| `0x24` | `REG_INPUT_5` (`in5`) | `hotspots_lag2` — `round(val * 100)` |
| `0x28` | `REG_INPUT_6` (`in6`) | `prev_hotspots` — `round(val * 100)` |
| `0x2C` | `REG_INPUT_7` (`in7`) | `rain_7d_sum` — `round(val * 100)` |
| `0x30` | `REG_INPUT_8` (`in8`) | `rain_mm` — `round(val * 100)` |
| `0x34` | `REG_INPUT_9` (`in9`) | `rh_pct` — `round(val * 100)` |
| `0x38` | `REG_INPUT_10` (`in10`) | `temp_c` — `round((val + 50.0) * 100)` |
| `0x3C` | `REG_INPUT_11` (`in11`) | `wind_mps` — `round(val * 100)` |
| `0x40` | `REG_RESULT` | Bits `1 downto 0` = binary risk (`"00"` = Non-Critical, `"01"` = Critical) |
