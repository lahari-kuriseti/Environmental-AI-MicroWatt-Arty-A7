from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import List

import joblib
import numpy as np
import pandas as pd
from sklearn.metrics import (
    accuracy_score,
    classification_report,
    confusion_matrix,
    f1_score,
    precision_recall_fscore_support,
)
from sklearn.tree import DecisionTreeClassifier, export_text

FEATURE_COLUMNS: List[str] = [
    "temp_c",
    "rh_pct",
    "wind_mps",
    "rain_mm",
    "rain_deficit_30d",
    "prev_hotspots",
]

CLASS_NAMES = {
    0: "0_Low",
    1: "1_Moderate",
    2: "2_High",
    3: "3_Critical",
}


def load_xy(csv_path: Path) -> tuple[pd.DataFrame, np.ndarray]:
    df = pd.read_csv(csv_path)
    missing = [c for c in FEATURE_COLUMNS + ["target"] if c not in df.columns]
    if missing:
        raise ValueError(f"Missing columns {missing} in {csv_path}")
    X = df[FEATURE_COLUMNS].copy()
    y = df["target"].astype(int).to_numpy()
    return X, y


def evaluate_split(clf: DecisionTreeClassifier, X: pd.DataFrame, y: np.ndarray, split_name: str) -> dict:
    preds = clf.predict(X)
    acc = float(accuracy_score(y, preds))
    macro_f1 = float(f1_score(y, preds, average="macro", zero_division=0))
    cm = confusion_matrix(y, preds, labels=[0, 1, 2, 3])

    prec, rec, f1, support = precision_recall_fscore_support(
        y, preds, labels=[0, 1, 2, 3], zero_division=0
    )

    per_class = {}
    for idx in range(4):
        per_class[CLASS_NAMES[idx]] = {
            "precision": round(float(prec[idx]), 4),
            "recall": round(float(rec[idx]), 4),
            "f1": round(float(f1[idx]), 4),
            "support": int(support[idx]),
        }

    print(f"\n=== {split_name.upper()} EVALUATION ===")
    print(f"Accuracy : {acc:.4f} ({acc * 100:.2f}%)")
    print(f"Macro-F1 : {macro_f1:.4f}")
    print("Confusion Matrix (rows=true, cols=pred, classes 0..3):")
    print(cm)
    print("\nClassification Report:")
    print(
        classification_report(
            y,
            preds,
            labels=[0, 1, 2, 3],
            target_names=[CLASS_NAMES[i] for i in range(4)],
            digits=4,
            zero_division=0,
        )
    )

    return {
        "accuracy": round(acc, 4),
        "macro_f1": round(macro_f1, 4),
        "high_critical_recall": {
            "2_High": round(float(rec[2]), 4),
            "3_Critical": round(float(rec[3]), 4),
        },
        "per_class": per_class,
        "confusion_matrix": cm.tolist(),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Train and evaluate Wildfire Decision Tree.")
    parser.add_argument("--data-dir", default="data/clean", help="Directory containing train.csv, val.csv, test.csv")
    parser.add_argument("--out-dir", default="models", help="Directory to save model and evaluation report")
    parser.add_argument("--depths", nargs="+", type=int, default=[4, 5, 6], help="Candidate max_depth values")
    parser.add_argument("--random-state", type=int, default=42)
    args = parser.parse_args()

    data_dir = Path(args.data_dir)
    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)

    X_train, y_train = load_xy(data_dir / "train.csv")
    X_val, y_val = load_xy(data_dir / "val.csv")
    X_test, y_test = load_xy(data_dir / "test.csv")

    best_depth = None
    best_score = (-1.0, -1.0)
    best_clf = None
    val_results = {}

    for depth in args.depths:
        clf = DecisionTreeClassifier(
            max_depth=depth,
            class_weight="balanced",
            random_state=args.random_state,
        )
        clf.fit(X_train, y_train)
        val_metrics = evaluate_split(clf, X_val, y_val, f"validation (max_depth={depth})")
        val_results[str(depth)] = val_metrics

        # Select depth primarily by macro-F1 on validation, breaking ties by mean recall on classes 2 & 3
        hc_recall = 0.5 * (
            val_metrics["high_critical_recall"]["2_High"]
            + val_metrics["high_critical_recall"]["3_Critical"]
        )
        score = (val_metrics["macro_f1"], hc_recall)
        if score > best_score:
            best_score = score
            best_depth = depth
            best_clf = clf

    assert best_clf is not None and best_depth is not None
    print(f"\n>>> Selected max_depth={best_depth} based on validation set.")
    print("\nDecision Tree Rules:")
    print(export_text(best_clf, feature_names=FEATURE_COLUMNS))

    # Touch test set once at the end using the validation-selected model
    test_metrics = evaluate_split(best_clf, X_test, y_test, f"test (selected max_depth={best_depth})")

    model_path = out_dir / "wildfire_dt.joblib"
    joblib.dump(
        {
            "model": best_clf,
            "feature_columns": FEATURE_COLUMNS,
            "class_names": CLASS_NAMES,
            "selected_max_depth": best_depth,
            "temp_offset_c": 50.0,
            "scale_factor": 100,
        },
        model_path,
    )

    report = {
        "selected_max_depth": best_depth,
        "feature_columns": FEATURE_COLUMNS,
        "validation_by_depth": val_results,
        "test_evaluation": test_metrics,
        "model_file": str(model_path),
    }
    report_path = out_dir / "train_report.json"
    with open(report_path, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2)

    print(f"\nSaved model to {model_path}")
    print(f"Saved training report to {report_path}")


if __name__ == "__main__":
    main()
