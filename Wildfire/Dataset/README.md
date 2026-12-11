# Wildfire Dataset

Status: **Completed** (Chronological splits and quantized VHDL test vectors generated)

This folder contains the cleaned dataset splits and quantized test vectors used to train and verify the wildfire risk prediction model (`DecisionTreeClassifier`, `max_depth=5`) for the MicroWatt Arty A7-100T hardware pipeline.

## Coverage & Scope
- **Region (India Bounding Box):** Latitude `8.14` to `34.97`, Longitude `68.45` to `97.10` (bounded to keep daily hotspot counts within practical hardware and pipeline constraints).
- **Time Window:** `2021–2025`, split chronologically (`70%` train / `15%` validation / `15%` test) so future periods are evaluated without time leakage.

## How Each Data Requirement Is Covered
- **Historical wildfire records:** Built from active-fire detections and historical hotspot activity (`prev_hotspots`), with forward-looking next-day hotspot counts mapped into 4 risk classes (`0` = Low, `1` = Moderate, `2` = High, `3` = Critical).
- **Temperature and humidity data:** Daily temperature (`temp_c`) and relative humidity (`rh_pct`) features (`temp_c` is shifted by `+50` so sub-zero values stay non-negative, then scaled by `× 100` into `unsigned(15 downto 0)`).
- **Wind speed and rainfall data:** Daily wind speed (`wind_mps`) and rainfall (`rain_mm`) features, scaled by `× 100` into `unsigned(15 downto 0)`.
- **Vegetation dryness data:** Represented via multi-week rainfall deficit (`rain_deficit_30d`) alongside temperature/humidity/hotspot signals, scaled by `× 100` into `unsigned(15 downto 0)`.
- **Dataset sources:** NASA FIRMS (MODIS / VIIRS active-fire detections) combined with NASA POWER (daily meteorological data). Large raw download files are excluded from GitHub to stay well within repository size limits.

## Files in This Folder
- `train.csv`: Chronological training split (`70%`).
- `val.csv`: Chronological validation split (`15%`).
- `test.csv`: Chronological held-out test split (`15%`, `275` rows).
- `test_vectors.csv`: Quantized `uint16` test inputs (`in0..in5`) and expected risk classes (`expected_risk`) used for `wildfire_ai.vhdl` and Wishbone peripheral verification.
