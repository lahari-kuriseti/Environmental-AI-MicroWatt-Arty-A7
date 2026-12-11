# Wildfire VHDL Implementation

Status: **Completed** (Decision-tree RTL core and Wishbone peripheral verified in GHDL)

This folder contains the synthesizable VHDL-2008 implementation of the trained wildfire risk classification model (`DecisionTreeClassifier`, `max_depth=5`) and its Wishbone slave peripheral for integration with MicroWatt on the Arty A7-100T FPGA.

## How Each Requirement Is Covered
- **Trained wildfire model implementation:** Implemented in `wildfire_ai.vhdl` as decision-tree branching logic over the 6 quantized inputs (`in0..in5` as `unsigned(15 downto 0)`), producing a 2-bit risk output (`risk` as `unsigned(1 downto 0)`: `0` = Low, `1` = Moderate, `2` = High, `3` = Critical).
- **VHDL source files:**
  - `wildfire_ai.vhdl`: Core decision-tree inference module (`clk`, `rst`, `start`, `in0..in5`, `risk`, `done`).
  - `environmental_ai_peripheral.vhdl`: 32-bit Wishbone classic slave (`wb_cyc_i`, `wb_stb_i`, `wb_we_i`, `wb_ack_o`) driving `wildfire_ai` with `HAZARD_SELECT = 2` (Wildfire).
- **FPGA inference logic:** Uses a clean 2-cycle registered flow—inputs are captured into `in_reg` when `start = '1'`, and the settled combinational tree result is registered into `risk_reg` with `done = '1'` on the following rising clock edge.
- **Model parameters:** All split thresholds from the trained scikit-learn decision tree are baked as fixed-point integer constants (`× 100` scaling, `+50` offset on `temp_c`), verified with `0` float-vs-quantized mismatches across `275` test rows.

## Wishbone Register Map (Byte Offsets)
- `0x00`: `REG_CONTROL` (write bit `0` = `1` to clear `done` and pulse `start`)
- `0x04`: `REG_STATUS` (bit `0` = `DONE`; write `1` to bit `0` to clear)
- `0x08`: `REG_HAZARD_SELECT` (`0` = Pollution, `1` = Flood, `2` = Wildfire)
- `0x10..0x24`: `REG_INPUT_0..5` (16-bit quantized feature inputs `in0..in5`)
- `0x28`: `REG_RESULT` (bits `1 downto 0` = predicted risk class `0..3`)
