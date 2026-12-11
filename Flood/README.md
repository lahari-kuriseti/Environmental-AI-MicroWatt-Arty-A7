# Flood classifier

Classifies whether a Kerala year was a **flood year** (class 1) or not (class 0) from rainfall, using a depth-4 decision tree
that runs in VHDL with integer comparisons only (no multipliers). It follows the project plan (see the table below).
It **classifies** a year's rainfall; it does not forecast future floods.

| Stage | Status |
|---|---|
| Dataset (`Dataset/`) | Done: 117 usable years (1902-2018), cleaned |
| Python (`Python/flood_training.py`, `export_vhdl.py`) | Done: trained, tuned on validation, evaluated |
| VHDL (`VHDL/flood_ai.vhdl`) | Done: passes GHDL synthesis elaboration (no latches) |
| Testbench (`Testbench/tb_flood.vhdl`) | Done: 139 vectors, **0 mismatches** vs. the integer Python model |
| Wishbone / MicroWatt integration | Not started |

## Results (see `Python/metrics.txt`)
Chronological split: train 1902-1982 (81 yrs), validation 1983-1999 (17), test 2000-2018 (19). Depth 4 was best on validation.

| | Accuracy | Precision | Recall | F1 | Confusion [[TN, FP],[FN, TP]] |
|---|---|---|---|---|---|
| Validation | 0.765 | 0.571 | 0.800 | 0.667 | [[9, 3],[1, 4]] |
| **Test** | **0.789** | 0.667 | 1.000 | 0.800 | [[7, 4],[0, 8]] |

Majority-class baseline on test: 0.579. Training accuracy 0.975, so the tree overfits. The test set is only 19 years (8 flood years), so these numbers are indicative, not precise.

## What follows the plan, and what does not
| Plan | This build |
|---|---|
| Chronological 70/15/15 split | Yes (81 / 17 / 19 years) |
| Decision tree, depth 4-6, tuned on validation | Yes (depth 4 chosen on validation F1) |
| Accuracy, precision, recall, F1, confusion matrix | Yes |
| 16-bit unsigned inputs, 2-bit `prediction`, `done` | Yes (`prediction` is `"01"` flood / `"00"` no flood) |
| "Previous rainfall" input | Offered as `PREV_JJAS` (previous year's Jun-Sep total); the feature selection did not pick it |
| Scale factor 100 | **x10 instead**: July reaches 1526.5 mm = 152,650 at x100, which exceeds 16 bits. The data is in 0.1 mm steps, so x10 is exact |
| Inputs: river level, discharge, soil moisture | **Not possible**: this dataset has rainfall only |
| 4 risk classes | **Not possible**: the dataset has a yes/no label only, so 2 classes |
| Label for a future horizon (e.g. next 6 h) | **No**: the label is for the same year |

## Limits
- The `FLOODS` label is **not documented** in the source repo. It matches "annual rainfall > 2914.6 mm" in 116 of 117 years, so it is
  rainfall-derived, not a record of observed inundation. `ANNUAL RAINFALL` and `YEAR` are therefore excluded from the inputs (target leakage).
- Verified in simulation only. No Vivado run, timing or resource figures, and no Wishbone hookup yet.

## Reproduce
```bash
cd Flood/Python && python3 flood_training.py && python3 export_vhdl.py
cd ../Testbench && ./run_ghdl.sh
```
Needs Python 3 with numpy, pandas and scikit-learn, plus GHDL.
