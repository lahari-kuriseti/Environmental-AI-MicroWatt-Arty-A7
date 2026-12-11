import argparse
from pathlib import Path
import pandas as pd
import requests


def main() -> None:
    parser = argparse.ArgumentParser(description="Download daily weather from NASA POWER.")
    parser.add_argument("--lat", type=float, required=True)
    parser.add_argument("--lon", type=float, required=True)
    parser.add_argument("--start", default="20210101")
    parser.add_argument("--end", default="20251231")
    parser.add_argument("--out", default="data/raw/weather_daily.csv")
    args = parser.parse_args()

    url = "https://power.larc.nasa.gov/api/temporal/daily/point"
    params = {
        "parameters": "T2M_MAX,RH2M,WS10M,PRECTOTCORR",
        "community": "AG",
        "longitude": args.lon,
        "latitude": args.lat,
        "start": args.start,
        "end": args.end,
        "format": "JSON",
    }

    resp = requests.get(url, params=params, timeout=60)
    resp.raise_for_status()
    data = resp.json()["properties"]["parameter"]

    dates = sorted(data["T2M_MAX"].keys())
    rows = [
        {
            "date": f"{d[:4]}-{d[4:6]}-{d[6:]}",
            "temp_c": data["T2M_MAX"][d],
            "rh_pct": data["RH2M"][d],
            "wind_mps": data["WS10M"][d],
            "rain_mm": data["PRECTOTCORR"][d],
        }
        for d in dates
    ]

    df = pd.DataFrame(rows)
    for col in ["temp_c", "rh_pct", "wind_mps", "rain_mm"]:
        df.loc[df[col] <= -900, col] = pd.NA

    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    df.to_csv(out_path, index=False)
    print(f"Saved {len(df)} daily rows to {out_path}")


if __name__ == "__main__":
    main()
