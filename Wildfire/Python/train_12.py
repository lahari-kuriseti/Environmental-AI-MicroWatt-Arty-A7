#!/usr/bin/env python3
from __future__ import annotations
import argparse, json
from pathlib import Path
import joblib, numpy as np, pandas as pd, sklearn
from sklearn.metrics import accuracy_score, f1_score, precision_recall_fscore_support
from sklearn.tree import DecisionTreeClassifier

FEATS_12 = [
    "doy_cos", "doy_sin", "hotspots_14d_mean", "hotspots_3d_mean",
    "hotspots_lag1", "hotspots_lag2", "prev_hotspots",
    "rain_7d_sum", "rain_mm", "rh_pct", "temp_c", "wind_mps",
]

def build_frame(csv_path: Path) -> pd.DataFrame:
    df = pd.read_csv(csv_path, parse_dates=["date"]).sort_values("date")
    df["hotspots_lag1"] = df["prev_hotspots"].shift(1)
    df["hotspots_lag2"] = df["prev_hotspots"].shift(2)
    df["hotspots_3d_mean"] = df["prev_hotspots"].shift(1).rolling(3).mean()
    df["hotspots_14d_mean"] = df["prev_hotspots"].shift(1).rolling(14).mean()
    df["rain_7d_sum"] = df["rain_mm"].shift(1).rolling(7).sum()
    doy = df["date"].dt.day_of_year
    df["doy_sin"] = np.sin(2 * np.pi * doy / 365.25)
    df["doy_cos"] = np.cos(2 * np.pi * doy / 365.25)
    df["target_crit"] = (df["target"] == 3).astype(int)
    return df.dropna().reset_index(drop=True)

def evaluate(clf, split: pd.DataFrame) -> dict:
    y = split["target_crit"]
    p = clf.predict(split[FEATS_12])
    prec, rec, f1, _ = precision_recall_fscore_support(y, p, labels=[0, 1], zero_division=0)
    return {
        "rows": int(len(split)),
        "date_from": str(split["date"].min().date()),
        "date_to": str(split["date"].max().date()),
        "critical_share": round(float(y.mean()), 4),
        "majority_baseline": round(float(max(y.mean(), 1 - y.mean())), 4),
        "accuracy": round(float(accuracy_score(y, p)), 4),
        "macro_f1": round(float(f1_score(y, p, average="macro")), 4),
        "critical_precision": round(float(prec[1]), 4),
        "critical_recall": round(float(rec[1]), 4),
        "critical_f1": round(float(f1[1]), 4),
    }

def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--data-dir", default="data/clean")
    ap.add_argument("--model-out", default="models/wildfire_dt.joblib")
    ap.add_argument("--report-out", default="models/train_12_report.json")
    args = ap.parse_args()

    data_dir = Path(args.data_dir)
    df = build_frame(data_dir / "wildfire_clean.csv")
    n = len(df)
    a, b = int(0.70 * n), int(0.85 * n)
    tr, va, te = df[:a], df[a:b], df[b:]

    for name, part in (("train_12", tr), ("val_12", va), ("test_12", te)):
        part[FEATS_12 + ["target_crit"]].to_csv(data_dir / f"{name}.csv", index=False)

    clf = DecisionTreeClassifier(max_depth=5, min_samples_leaf=10, random_state=42)
    clf.fit(tr[FEATS_12], tr["target_crit"])

    report = {
        "task": "critical_binary (target==3 vs <3)",
        "model": "DecisionTreeClassifier(max_depth=5, min_samples_leaf=10, random_state=42)",
        "features": FEATS_12,
        "sklearn_version": sklearn.__version__,
        "train": {"rows": int(len(tr)), "critical_share": round(float(tr["target_crit"].mean()), 4)},
        "val": evaluate(clf, va),
        "test": evaluate(clf, te),
    }
    for split in ("val", "test"):
        r = report[split]
        print(f"\n=== {split.upper()} rows={r['rows']} ({r['date_from']} .. {r['date_to']}) ===")
        print(f"Critical share        : {r['critical_share']*100:.2f}%")
        print(f"Majority baseline     : {r['majority_baseline']*100:.2f}%")
        print(f"Accuracy              : {r['accuracy']*100:.2f}%")
        print(f"Macro-F1              : {r['macro_f1']:.4f}")
        print(f"Critical P / R / F1   : {r['critical_precision']:.4f} / {r['critical_recall']:.4f} / {r['critical_f1']:.4f}")

    Path(args.model_out).parent.mkdir(parents=True, exist_ok=True)
    joblib.dump({"model": clf, "features": FEATS_12, "task": "critical_binary",
                 "sklearn_version": sklearn.__version__}, args.model_out)
    Path(args.report_out).write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"\nSaved {args.model_out} and {args.report_out} (scikit-learn {sklearn.__version__})")

if __name__ == "__main__":
    main()
