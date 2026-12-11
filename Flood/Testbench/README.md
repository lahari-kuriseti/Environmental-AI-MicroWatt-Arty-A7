# Testbench

- `tb_flood.vhdl`: self-checking testbench. For each line of `test_vectors.txt` it applies the inputs, pulses `start`, and checks
  `prediction` against the expected class from the integer Python model. It also checks that `done` rises exactly one clock after `start`.
- `test_vectors.txt`: 139 vectors (`x0 x1 x2 x3 x4 expected_class`): 2 extremes, 20 threshold-boundary vectors (each threshold at T and T+1), 117 dataset years.
- `run_ghdl.sh`: compile and run with GHDL (VHDL-2008).
- `sim_results.txt`: last run.

Result: `vectors=139  mismatches=0  handshake_errors=0` -> PASS.
Mutation check: changing one threshold in the VHDL by 1 (6188 -> 6187) makes the testbench report a mismatch and fail, so it can detect errors.

Status: verified in GHDL simulation. Not yet integrated with Wishbone/MicroWatt.
