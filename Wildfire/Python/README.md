# Wildfire Python Model

Status: **Completed** (12-feature binary Critical-risk Decision Tree trained, evaluated, quantized, and exported to VHDL)

This folder contains the Python pipeline used to preprocess the cleaned dataset, engineer leak-free temporal and seasonal features, train and evaluate the wildfire risk classifier (`DecisionTreeClassifier`, `max_depth=5`, `min_samples_leaf=10`), and export quantized `unsigned(15 downto 0)` parameters to VHDL-2008 for the MicroWatt Arty A7-100T FPGA.

## How Each Requirement Is Covered
- **Data preprocessing:** `fetch_weather.py` and `prepare.py` pull and merge NASA FIRMS active-fire detections with NASA POWER daily meteorological records (India bounding box, 2021–2025) into `wildfire_clean.csv`. Rows are split strictly chronologically (70% train / 15% validation / 15% test) to avoid future data leakage.
- **Feature extraction:** Constructs 12 leak-free features from past-only observations (`shift(1)` for lagged and rolling windows):
  - `doy_cos`, `doy_sin` (cyclical day-of-year seasonality)
  - `hotspots_14d_mean`, `hotspots_3d_mean`, `hotspots_lag1`, `hotspots_lag2`, `prev_hotspots` (historical fire momentum)
  - `rain_7d_sum`, `rain_mm`, `rh_pct`, `temp_c`, `wind_mps` (meteorological conditions)
- **Model training:** Trains a binary `sklearn.tree.DecisionTreeClassifier` (`max_depth=5`, `min_samples_leaf=10`, `random_state=42`) targeting **Critical Wildfire Risk** (`target_crit = 1` when original 4-class `target == 3`, else `0` = Non-Critical). Saved as `wildfire_dt.joblib`.
- **Model evaluation:** Evaluated on the untouched chronological test split (`test_12.csv`, 272 rows):
  - **Test Accuracy:** `0.8529` (vs. `0.78` majority baseline)
  - **Macro F1:** `0.7622`
  - **Non-Critical (0):** Precision `0.8811` | Recall `0.9390` | F1 `0.9091` (support: 213)
  - **Critical (1):** Precision `0.7111` | Recall `0.5424` | F1 `0.6154` (support: 59)
- **Exporting trained model parameters:** Quantizes all input features and tree split thresholds to `uint16` (`unsigned(15 downto 0)`) and emits synthesizable VHDL branching logic (`vhdl/wildfire_ai.vhdl`) plus test vectors (`vectors/test_vectors.csv`):
  - `doy_cos`, `doy_sin`: `round((val + 1.0) * 1000)`
  - `temp_c`: `round((val + 50.0) * 100)`
  - All other 9 features: `round(val * 100)`
  - **Float-vs-quantized verification:** `0` mismatches on `train_12` (1,267 rows), `val_12` (272 rows), and `test_12` (272 rows).

## Files in This Folder
- `fetch_weather.py`: Downloads daily meteorological data from NASA POWER.
- `prepare.py`: Cleans and merges NASA FIRMS + NASA POWER into `wildfire_clean.csv`.
- `train.py`: Original 4-class baseline training script (`0.4873` accuracy, kept for comparison).
- `export_vhdl.py`: Quantization and VHDL/test-vector export script reference.
- `wildfire_dt.joblib`: Serialized active 12-feature `Critical (==3)` binary Decision Tree (`max_depth=5`, `min_samples_leaf=10`).
