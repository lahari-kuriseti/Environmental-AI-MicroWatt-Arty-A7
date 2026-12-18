# Wildfire Dataset

Status: **Completed** (12-feature chronological splits and quantized VHDL test vectors generated)

This folder contains the cleaned dataset splits and quantized test vectors used to train and verify the wildfire risk prediction model (`DecisionTreeClassifier`, `max_depth=5`, `min_samples_leaf=10`) for the MicroWatt Arty A7-100T hardware pipeline.

## Coverage & Scope
- **Region (India Bounding Box):** Latitude 8.14 to 34.97, Longitude 68.45 to 97.10 (bounded to keep daily hotspot counts within practical hardware and pipeline constraints).
- **Time Window:** 2021–2025, split chronologically (70% train / 15% validation / 15% test) so future periods are evaluated without time leakage.
- **Target Definition:** Binary **Critical Wildfire Risk** classification derived from the 4-class next-day hotspot buckets (`target_crit = 1` when original `target == 3` / Critical, else `0` = Non-Critical).

## How Each Data Requirement Is Covered
- **Historical wildfire records & temporal momentum:** Built from NASA FIRMS active-fire detections (`prev_hotspots`, `hotspots_lag1`, `hotspots_lag2`, `hotspots_3d_mean`, and `hotspots_14d_mean` using past-only `shift(1)` windows to prevent leakage), scaled by × 100 into `unsigned(15 downto 0)`.
- **Seasonality encoding:** Cyclical day-of-year features (`doy_cos`, `doy_sin`) shifted by `+1.0` so values in `[-1, 1]` remain non-negative, then scaled by × 1000 into `unsigned(15 downto 0)`.
- **Temperature and humidity data:** Daily temperature (`temp_c`, shifted by `+50.0` before × 100 scaling) and relative humidity (`rh_pct`, scaled by × 100) into `unsigned(15 downto 0)`.
- **Wind speed and rainfall data:** Daily wind speed (`wind_mps`), daily rainfall (`rain_mm`), and 7-day rolling rainfall sum (`rain_7d_sum`), scaled by × 100 into `unsigned(15 downto 0)`.
- **Dataset sources:** NASA FIRMS (MODIS / VIIRS active-fire detections) combined with NASA POWER (daily meteorological data). Large raw download files are excluded from GitHub to stay well within repository size limits.

## Files in This Folder
- `wildfire_clean.csv`: Cleaned base daily dataset containing raw weather, hotspot counts, and original 4-class `target`.
- `dataset_summary.json`: Summary metadata for the cleaned base dataset.
- `train_12.csv`: Active 12-feature chronological training split (1,267 rows, 70%).
- `val_12.csv`: Active 12-feature chronological validation split (272 rows, 15%).
- `test_12.csv`: Active 12-feature chronological held-out test split (272 rows, 15%).
- `test_vectors.csv`: Quantized `uint16` test inputs (`in0..in11`) and expected binary risk classes (`expected_risk`: `0` = Non-Critical, `1` = Critical) used for `wildfire_ai.vhdl` and Wishbone peripheral verification.
