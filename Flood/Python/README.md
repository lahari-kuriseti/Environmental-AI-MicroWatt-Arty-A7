# Python: training and export

- `flood_training.py`: cleans the data, adds `PREV_JJAS` (previous year's Jun-Sep total), splits chronologically 70/15/15,
  picks 5 inputs by ANOVA F-score on the training years only, trains depth 4, 5 and 6 trees, chooses the depth on the **validation** set
  (highest F1, ties to the shallower tree), reports accuracy / precision / recall / F1 / confusion matrix, and writes
  `flood_model.json` (integer tree + expected class per year), `metrics.txt` and `../Dataset/flood_clean.csv`.
- `export_vhdl.py`: generates `../VHDL/flood_ai.vhdl` and `../Testbench/test_vectors.txt` from `flood_model.json`.
  Splits whose two branches give the same class are pruned (behaviour unchanged): 12 splits become 10.
- `metrics.txt`: the full report, including every integer threshold.

Selected inputs, in fixed order: x0 MAY, x1 JUN, x2 JUL, x3 AUG, x4 SEP. Encoding: `floor(rainfall_mm x 10)`, fits unsigned 16-bit (max used 15,265).
The integer model agrees with the floating-point model on all 117 years.
