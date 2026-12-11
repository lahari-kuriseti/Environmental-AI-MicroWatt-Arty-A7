# Wildfire Detection and Classification — Python Pipeline

## Project Overview
This module focuses on developing a dataset-based AI system for wildfire detection and risk classification using Python and FPGA implementation for MicroWatt on the Arty A7-100T FPGA.

## Project Status
**Completed** — Data preprocessing, `DecisionTreeClassifier` (`max_depth=5`) training, evaluation, fixed-point quantization (`0` float-vs-quantized mismatches), and VHDL/test-vector export (`wildfire_ai.vhdl` and `test_vectors.csv`) are complete. Wishbone peripheral simulation is verified in GHDL; full MicroWatt SoC integration follows in the shared integration phase.

## Objectives
- Collect historical wildfire datasets (NASA FIRMS MODIS/VIIRS active-fire data and NASA POWER daily weather data for India, `lat 8.14–34.97`, `lon 68.45–97.10`, `2021–2025`).
- Preprocess temperature, humidity, wind speed, rainfall, 30-day rainfall deficit, and prior hotspot features with chronological splitting (`70%` train / `15%` val / `15%` test).
- Train a machine learning model using Python (`DecisionTreeClassifier`, `max_depth=5`).
- Evaluate model performance on the chronological test set (`275` samples).
- Export quantized decision-tree logic and test vectors to VHDL (`wildfire_ai.vhdl` and `test_vectors.csv`).
- Integrate the wildfire AI module with MicroWatt on the Arty A7-100T FPGA via the Wishbone peripheral.

## Input Features & Fixed-Point Scaling (`unsigned(15 downto 0)`)
- **Temperature (`temp_c`):** Shifted by `+50` and scaled by `× 100` (`in0`).
- **Relative humidity (`rh_pct`):** Scaled by `× 100` (`in1`).
- **Wind speed (`wind_mps`):** Scaled by `× 100` (`in2`).
- **Rainfall (`rain_mm`):** Scaled by `× 100` (`in3`).
- **Vegetation dryness / rainfall deficit (`rain_deficit_30d`):** 30-day rainfall deficit scaled by `× 100` (`in4`).
- **Prior hotspot activity (`prev_hotspots`):** Previous hotspot feature scaled by `× 100` (`in5`).

## Expected Output
Wildfire risk classification (`0..3`, mapped from forward-looking next-day hotspot counts):
- `0` — **Low**
- `1` — **Moderate**
- `2` — **High**
- `3` — **Critical**

## Test Evaluation Summary (`275` Held-Out Test Rows)
- **Overall Test Accuracy:** `0.4873` (`48.73%`)
- **Per-Class Recall:**
  - Class `0` (Low): `0.8400` (support: `50`)
  - Class `1` (Moderate): `0.2113` (support: `71`)
  - Class `2` (High): `0.4516` (support: `93`)
  - Class `3` (Critical): `0.5738` (support: `61`)
- **Quantization Check:** `0` mismatches between floating-point tree predictions and quantized `uint16` tree predictions across all `275` test rows.

## Files & Tools
- **Files:** `fetch_weather.py`, `prepare.py`, `train.py`, `export_vhdl.py`, `wildfire_dt.joblib`
- **Tools & Technologies:** Python (`pandas`, `numpy`, `scikit-learn`, `joblib`, `matplotlib`), Machine Learning, VHDL, GHDL, MicroWatt, Arty A7-100T FPGA

