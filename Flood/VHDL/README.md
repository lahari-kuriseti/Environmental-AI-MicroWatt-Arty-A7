# VHDL

`flood_ai.vhdl` is generated (do not edit by hand; re-run `Python/export_vhdl.py`).

Ports: `clk`, `rst` (synchronous, active high), `x0..x4` (unsigned 16-bit, rainfall x 10 for MAY..SEP), `start`,
`prediction` (2-bit: `"01"` = flood year, `"00"` = no flood), `done`.
Pulse `start` for one clock; one clock later `done` is high for one cycle and `prediction` holds the result.

The port names `x0..x4` are an assumption: align them with the pollution block's entity once that file is in the repo,
so all three hazards can share one accelerator interface.
