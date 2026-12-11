from __future__ import annotations

import argparse
import glob
import json
from pathlib import Path
from typing import List

import numpy as np
import pandas as pd


FEATURE_COLUMNS: List[str] = [
    "temp_c",
    "rh_pct",
    "wind_mps",
    "rain_mm",
    "rain_deficit_30d",
    "prev_hotspots",
]


def load_firms_data(
    firms_pattern: str,
    lat_bounds: tuple[float, float] | None = None,
    lon_bounds: tuple[float, float] | None = None,
) -> pd.DataFrame:
    files = sorted(glob.glob(firms_pattern))
    if not files:
        raise FileNotFoundError(f"No FIRMS CSV files matched pattern: {firms_pattern}")

    frames = [pd.read_csv(f) for f in files]
    df = pd.concat(frames, ignore_index=True)

    if "acq_date" not in df.columns:
        raise ValueError(f"FIRMS data missing 'acq_date'. Found columns: {list(df.columns)}")

    df["date"] = pd.to_datetime(df["acq_date"], errors="coerce").dt.normalize()
    df = df.dropna(subset=["date"])

    if lat_bounds is not None and "latitude" in df.columns:
        df["latitude"] = pd.to_numeric(df["latitude"], errors="coerce")
        df = df[(df["latitude"] >= lat_bounds[0]) & (df["latitude"] <= lat_bounds[1])]

    if lon_bounds is not None and "longitude" in df.columns:
        df["longitude"] = pd.to_numeric(df["longitude"], errors="coerce")
        df = df[(df["longitude"] >= lon_bounds[0]) & (df["longitude"] <= lon_bounds[1])]

    dedup_cols = [
        c for c in ["latitude", "longitude", "acq_date", "acq_time", "satellite", "instrument"]
        if c in df.columns
    ]
    if dedup_cols:
        df = df.drop_duplicates(subset=dedup_cols)

    agg_dict: dict[str, tuple[str, str]] = {"hotspot_count": ("date", "count")}
    if "frp" in df.columns:
        df["frp"] = pd.to_numeric(df["frp"], errors="coerce").clip(lower=0.0)
        agg_dict["total_frp"] = ("frp", "sum")

    return df.groupby("date", as_index=False).agg(**agg_dict)


def normalize_weather_columns(df: pd.DataFrame) -> pd.DataFrame:
    rename_map = {
        "DATE": "date",
        "datetime": "date",
        "T2M_MAX": "temp_c",
        "T2M": "temp_c",
        "temperature_2m_max": "temp_c",
        "temperature_2m": "temp_c",
        "temp": "temp_c",
        "RH2M": "rh_pct",
        "relative_humidity_2m": "rh_pct",
        "rh": "rh_pct",
        "humidity": "rh_pct",
        "WS2M": "wind_mps",
        "WS10M": "wind_mps",
        "wind_speed_10m": "wind_mps",
        "wind_speed": "wind_mps",
        "wind": "wind_mps",
        "PRECTOTCORR": "rain_mm",
        "precipitation_sum": "rain_mm",
        "rainfall": "rain_mm",
        "precip": "rain_mm",
    }
    present_renames = {k: v for k, v in rename_map.items() if k in df.columns and v not in df.columns}
    df = df.rename(columns=present_renames)

    if "date" not in df.columns:
        raise ValueError(f"Weather data missing 'date' column. Found: {list(df.columns)}")

    df["date"] = pd.to_datetime(df["date"], errors="coerce").dt.normalize()
    df = df.dropna(subset=["date"]).drop_duplicates(subset=["date"])

    required = ["temp_c", "rh_pct", "wind_mps", "rain_mm"]
    missing = [c for c in required if c not in df.columns]
    if missing:
        raise ValueError(f"Weather data missing required columns {missing}. Found: {list(df.columns)}")

    for col in required:
        df[col] = pd.to_numeric(df[col], errors="coerce")

    return df[["date"] + required]


def clean_and_engineer_features(firms_daily: pd.DataFrame, weather_daily: pd.DataFrame) -> pd.DataFrame:
    weather_daily = weather_daily.sort_values("date").reset_index(drop=True)
    full_dates = pd.date_range(start=weather_daily["date"].min(), end=weather_daily["date"].max(), freq="D")
    calendar = pd.DataFrame({"date": full_dates})

    df = calendar.merge(weather_daily, on="date", how="left").merge(firms_daily, on="date", how="left")

    df["hotspot_count"] = pd.to_numeric(df["hotspot_count"], errors="coerce").fillna(0.0)
    if "total_frp" in df.columns:
        df["total_frp"] = pd.to_numeric(df["total_frp"], errors="coerce").fillna(0.0)

    df.loc[(df["temp_c"] < -60.0) | (df["temp_c"] > 65.0), "temp_c"] = np.nan
    df.loc[(df["rh_pct"] < 0.0) | (df["rh_pct"] > 100.0), "rh_pct"] = np.nan
    df.loc[(df["wind_mps"] < 0.0) | (df["wind_mps"] > 120.0), "wind_mps"] = np.nan
    df.loc[(df["rain_mm"] < 0.0) | (df["rain_mm"] > 1000.0), "rain_mm"] = np.nan
    df.loc[df["hotspot_count"] < 0.0, "hotspot_count"] = np.nan

    for col in ["temp_c", "rh_pct", "wind_mps", "rain_mm"]:
        df[col] = df[col].interpolate(method="linear", limit=3).ffill().bfill()

    df["hotspot_count"] = df["hotspot_count"].ffill().fillna(0.0)
    df = df.sort_values("date").reset_index(drop=True)

    roll30_sum = df["rain_mm"].rolling(window=30, min_periods=1).sum()
    roll30_expected = df["rain_mm"].rolling(window=30, min_periods=1).mean() * 30.0
    df["rain_deficit_30d"] = (roll30_expected - roll30_sum).clip(lower=0.0)

    df["prev_hotspots"] = df["hotspot_count"].shift(1).fillna(0.0).clip(lower=0.0)
    return df


def assign_forward_risk_class(next_day_hotspots: float, mod_max: int = 5, high_max: int = 20) -> int:
    if pd.isna(next_day_hotspots) or next_day_hotspots <= 0:
        return 0
    if next_day_hotspots <= mod_max:
        return 1
    if next_day_hotspots <= high_max:
        return 2
    return 3


def chronological_split(df: pd.DataFrame, train_frac: float = 0.70, val_frac: float = 0.15):
    n = len(df)
    if n < 10:
        raise ValueError(f"Dataset too small ({n} rows) for a 70/15/15 split.")

    train_end = int(n * train_frac)
    val_end = train_end + int(n * val_frac)

    return df.iloc[:train_end].copy(), df.iloc[train_end:val_end].copy(), df.iloc[val_end:].copy()


def main() -> None:
    parser = argparse.ArgumentParser(description="Prepare wildfire dataset for Decision Tree + VHDL export.")
    parser.add_argument("--firms", default="data/raw/firms_*.csv")
    parser.add_argument("--weather", default="data/raw/weather_daily.csv")
    parser.add_argument("--out-dir", default="data/clean")
    parser.add_argument("--mod-max", type=int, default=5)
    parser.add_argument("--high-max", type=int, default=20)
    parser.add_argument("--lat-min", type=float, default=None)
    parser.add_argument("--lat-max", type=float, default=None)
    parser.add_argument("--lon-min", type=float, default=None)
    parser.add_argument("--lon-max", type=float, default=None)
    args = parser.parse_args()

    lat_bounds = (args.lat_min, args.lat_max) if (args.lat_min is not None and args.lat_max is not None) else None
    lon_bounds = (args.lon_min, args.lon_max) if (args.lon_min is not None and args.lon_max is not None) else None

    firms_daily = load_firms_data(args.firms, lat_bounds=lat_bounds, lon_bounds=lon_bounds)
    weather_raw = pd.read_csv(args.weather)
    weather_daily = normalize_weather_columns(weather_raw)

    df = clean_and_engineer_features(firms_daily, weather_daily)

    df["next_day_hotspots"] = df["hotspot_count"].shift(-1)
    df = df.dropna(subset=["next_day_hotspots"]).reset_index(drop=True)
    df["target"] = df["next_day_hotspots"].apply(
        lambda x: assign_forward_risk_class(x, mod_max=args.mod_max, high_max=args.high_max)
    ).astype(int)

    keep_cols = ["date"] + FEATURE_COLUMNS + ["hotspot_count", "next_day_hotspots", "target"]
    df = df[keep_cols].dropna(subset=FEATURE_COLUMNS + ["target"]).sort_values("date").reset_index(drop=True)

    train_df, val_df, test_df = chronological_split(df, train_frac=0.70, val_frac=0.15)

    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)

    df.to_csv(out_dir / "wildfire_clean.csv", index=False)
    train_df.to_csv(out_dir / "train.csv", index=False)
    val_df.to_csv(out_dir / "val.csv", index=False)
    test_df.to_csv(out_dir / "test.csv", index=False)

    summary = {
        "total_rows": len(df),
        "date_start": str(df["date"].min().date()),
        "date_end": str(df["date"].max().date()),
        "features": FEATURE_COLUMNS,
        "label_thresholds": {
            "0_Low": "next_day_hotspots == 0",
            "1_Moderate": f"1 <= next_day_hotspots <= {args.mod_max}",
            "2_High": f"{args.mod_max + 1} <= next_day_hotspots <= {args.high_max}",
            "3_Critical": f"next_day_hotspots > {args.high_max}",
        },
        "splits": {
            "train": len(train_df),
            "val": len(val_df),
            "test": len(test_df),
        },
        "class_counts_total": df["target"].value_counts().sort_index().to_dict(),
        "class_counts_test": test_df["target"].value_counts().sort_index().to_dict(),
    }

    with open(out_dir / "dataset_summary.json", "w", encoding="utf-8") as f:
        json.dump(summary, f, indent=2)

    print("Saved cleaned wildfire dataset to:", out_dir.resolve())
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
