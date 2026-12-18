# Wildfire Detection and Classification — Python Pipeline

## Project Overview
This module focuses on developing a dataset-based AI system for wildfire detection and risk classification using Python and FPGA implementation for MicroWatt on the Arty A7-100T FPGA.

## Project Status
**Completed** — Data preprocessing, 12-feature binary `DecisionTreeClassifier` (`max_depth=5`, `min_samples_leaf=10`) training, evaluation, fixed-point quantization (`0` float-vs-quantized mismatches across all 1,811 rows), and VHDL/test-vector export (`wildfire_ai.vhdl` and `test_vectors.csv`) are complete. Core (`272/272`, `0` mismatches) and Wishbone peripheral (`25/25`, `0` errors) simulations are verified in GHDL; full MicroWatt SoC integration follows in the shared integration phase.

## Objectives
- Collect historical wildfire datasets (NASA FIRMS MODIS/VIIRS active-fire data and NASA POWER daily weather data for India, lat 8.14–34.97, lon 68.45–97.10, 2021–2025).
- Engineer 12 leak-free temporal, seasonal, and meteorological features using past-only `shift(1)` windows with chronological splitting (70% train / 15% val / 15% test).
- Train a binary machine learning model using Python (`DecisionTreeClassifier`, `max_depth=5`, `min_samples_leaf=10`) targeting Critical Wildfire Risk (`target == 3`).
- Evaluate model performance on the held-out chronological test set (272 samples).
- Export quantized decision-tree logic and test vectors to VHDL (`wildfire_ai.vhdl` and `test_vectors.csv`).
- Integrate the wildfire AI module with MicroWatt on the Arty A7-100T FPGA via the Wishbone peripheral (`REG_INPUT_0..11` at `0x10..0x3C`, `REG_RESULT` at `0x40`).

## Input Features & Fixed-Point Scaling (`unsigned(15 downto 0)`)
- **Cyclical day-of-year cosine (`doy_cos`, `in0`):** Shifted by `+1.0` and scaled by `× 1000` (`round((val + 1.0) * 1000)`).
- **Cyclical day-of-year sine (`doy_sin`, `in1`):** Shifted by `+1.0` and scaled by `× 1000` (`round((val + 1.0) * 1000)`).
- **14-day hotspot mean (`hotspots_14d_mean`, `in2`):** Scaled by `× 100`.
- **3-day hotspot mean (`hotspots_3d_mean`, `in3`):** Scaled by `× 100`.
- **Hotspots lag 1 (`hotspots_lag1`, `in4`):** Scaled by `× 100`.
- **Hotspots lag 2 (`hotspots_lag2`, `in5`):** Scaled by `× 100`.
- **Prior hotspot activity (`prev_hotspots`, `in6`):** Scaled by `× 100`.
- **7-day rainfall sum (`rain_7d_sum`, `in7`):** Scaled by `× 100`.
- **Rainfall (`rain_mm`, `in8`):** Scaled by `× 100`.
- **Relative humidity (`rh_pct`, `in9`):** Scaled by `× 100`.
- **Temperature (`temp_c`, `in10`):** Shifted by `+50.0` and scaled by `× 100` (`round((val + 50.0) * 100)`).
- **Wind speed (`wind_mps`, `in11`):** Scaled by `× 100`.

## Expected Output
Binary Critical Wildfire Risk classification (2-bit `risk` output derived from original 4-class next-day hotspot buckets, where `1` = original `target == 3`):
- `"00"` (`0`) — **Non-Critical**
- `"01"` (`1`) — **Critical**

## Test Evaluation Summary (272 Held-Out Test Rows)
- **Overall Test Accuracy:** `0.8529` (`85.29%`, vs. `0.78` majority baseline)
- **Macro F1:** `0.7622`
- **Per-Class Metrics:**
  - **Non-Critical (`0`):** Precision `0.8811` | Recall `0.9390` | F1 `0.9091` (support: 213)
  - **Critical (`1`):** Precision `0.7111` | Recall `0.5424` | F1 `0.6154` (support: 59)
- **Quantization Check:** `0` mismatches between floating-point tree predictions and quantized `uint16` tree predictions across all 1,811 rows (`train_12`: 1,267, `val_12`: 272, `test_12`: 272).
- **GHDL Verification:** `tb_wildfire` passed **272/272** vectors (`0` mismatches, `@10915ns`); `tb_environmental_ai_peripheral` passed **25/25** Wishbone transactions (`0` errors, `@11325ns`).

## Files & Tools
- **Files:** `fetch_weather.py`, `prepare.py`, `train.py` (original 4-class baseline, `0.4873`), `export_vhdl.py`, `wildfire_dt.joblib` (active 12-feature Critical binary model)
- **Tools & Technologies:** Python (`pandas`, `numpy`, `scikit-learn`, `joblib`, `matplotlib`), Machine Learning, VHDL-2008, GHDL, MicroWatt, Arty A7-100T FPGA
