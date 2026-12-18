#!/usr/bin/env python3
"""Flood classifier training, following the project plan.

Plan items implemented here:
  * chronological 70 / 15 / 15 train / validation / test split (no shuffling)
  * shallow decision tree, depth 4-6 chosen on the VALIDATION set
  * accuracy, precision, recall, F1 and confusion matrix (false negatives matter most for floods)
  * integer thresholds for VHDL (inputs are unsigned 16-bit)
  * "previous rainfall" input: the previous year's Jun-Sep (monsoon) total

Scale factor: the plan suggests x100, but July rainfall reaches 1526.5 mm, i.e. 152,650 at x100, which
does not fit the plan's 16-bit inputs (max 65,535). The data is recorded to 0.1 mm, so x10 is exact
(lossless) and fits in 16 bits (max 15,265). SCALE = 10 is therefore used.

Run:  python3 flood_training.py      (writes flood_model.json, metrics.txt, ../Dataset/flood_clean.csv)
"""
import json
import math
from decimal import Decimal
from pathlib import Path

import numpy as np
import pandas as pd
from sklearn.feature_selection import SelectKBest, f_classif
from sklearn.metrics import accuracy_score, confusion_matrix, f1_score, precision_score, recall_score
from sklearn.pipeline import Pipeline
from sklearn.tree import DecisionTreeClassifier

HERE = Path(__file__).resolve().parent
DATA = HERE.parent / "Dataset"
MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
CANDIDATES = MONTHS + ["PREV_JJAS"]
N_FEATURES, DEPTHS, SEED, SCALE = 5, (4, 5, 6), 42, 10
MAX_INPUT = 2 ** 16 - 1

# ------------------------------------------------------------ 1. load + clean
raw = pd.read_csv(DATA / "kerala_rainfall.csv")
raw.columns = [c.strip() for c in raw.columns]
n_raw = len(raw)
df = raw.drop_duplicates().dropna(subset=MONTHS + ["FLOODS"]).sort_values("YEAR").reset_index(drop=True)
df["flood"] = (df["FLOODS"].str.strip().str.upper() == "YES").astype(int)
assert set(df["FLOODS"].str.strip().str.upper()) <= {"YES", "NO"}
# ANNUAL RAINFALL is not an input: the label is (almost) a threshold on it -> target leakage.
leak = df["ANNUAL RAINFALL"]
best_t = min(sorted(leak.unique()), key=lambda t: int(((leak > t).astype(int) != df["flood"]).sum()))
leak_err = int(((leak > best_t).astype(int) != df["flood"]).sum())

# "previous rainfall": previous year's Jun-Sep total (first year has no previous year -> dropped)
jjas = df[["JUN", "JUL", "AUG", "SEP"]].apply(lambda r: round(float(sum(Decimal(str(v)) for v in r)), 1), axis=1)
df["PREV_JJAS"] = jjas.shift(1)
assert (df["YEAR"].diff().dropna() == 1).all(), "years must be consecutive for the lag feature"
df = df.dropna(subset=["PREV_JJAS"]).reset_index(drop=True)
df[["YEAR"] + CANDIDATES + ["flood"]].to_csv(DATA / "flood_clean.csv", index=False)

# ------------------------------------------------------------ 2. chronological 70/15/15 split
n = len(df)
n_tr, n_va = int(0.70 * n), int(0.15 * n)
tr, va, te = df.iloc[:n_tr], df.iloc[n_tr:n_tr + n_va], df.iloc[n_tr + n_va:]
Xtr, ytr, Xva, yva, Xte, yte = (tr[CANDIDATES], tr["flood"], va[CANDIDATES], va["flood"],
                                te[CANDIDATES], te["flood"])


def scores(y, p):
    tn, fp, fn, tp = confusion_matrix(y, p, labels=[0, 1]).ravel()
    return dict(acc=accuracy_score(y, p), prec=precision_score(y, p, zero_division=0),
                rec=recall_score(y, p, zero_division=0), f1=f1_score(y, p, zero_division=0),
                tn=int(tn), fp=int(fp), fn=int(fn), tp=int(tp))


def make(depth):
    return Pipeline([("select", SelectKBest(f_classif, k=N_FEATURES)),          # fitted on training years only
                     ("tree", DecisionTreeClassifier(max_depth=depth, random_state=SEED))])


# ------------------------------------------------------------ 3. choose depth on validation (F1, then smaller depth)
fits = {d: make(d).fit(Xtr, ytr) for d in DEPTHS}
val = {d: scores(yva, fits[d].predict(Xva)) for d in DEPTHS}
depth = max(DEPTHS, key=lambda d: (round(val[d]["f1"], 6), -d))
model = fits[depth]
feats = [c for c, k in zip(CANDIDATES, model.named_steps["select"].get_support()) if k]
tree = model.named_steps["tree"]
te_s, tr_s = scores(yte, model.predict(Xte)), scores(ytr, model.predict(Xtr))

# ------------------------------------------------------------ 4. integer export
def quant(v):                                   # floor(value x SCALE), exact decimal arithmetic
    return int(math.floor(Decimal(str(round(float(v), 4))) * SCALE))


t = tree.tree_
nodes = []
for i in range(t.node_count):
    if t.children_left[i] == -1:
        nodes.append({"leaf": True, "cls": int(np.argmax(t.value[i]))})
    else:                                       # sklearn rule: go left when x <= threshold
        nodes.append({"leaf": False, "feat": int(t.feature[i]),
                      "thr_int": int(math.floor(Decimal(str(round(float(t.threshold[i]), 6))) * SCALE)),
                      "left": int(t.children_left[i]), "right": int(t.children_right[i])})


def predict_int(q):
    k = 0
    while not nodes[k]["leaf"]:
        k = nodes[k]["left"] if q[nodes[k]["feat"]] <= nodes[k]["thr_int"] else nodes[k]["right"]
    return nodes[k]["cls"]


Q = np.array([[quant(v) for v in row] for row in df[feats].to_numpy()])
assert Q.max() <= MAX_INPUT, f"input exceeds 16 bits: {Q.max()}"
assert all(n_["thr_int"] <= MAX_INPUT for n_ in nodes if not n_["leaf"])
py_float = model.predict(df[CANDIDATES])
py_int = np.array([predict_int(list(r)) for r in Q])
int_mismatch = int((py_float != py_int).sum())
assert int_mismatch == 0, "integer model disagrees with float model"

json.dump({"features": feats, "scale": SCALE, "max_depth": depth, "nodes": nodes,
           "vectors": [{"x": list(map(int, q)), "y": int(p), "year": int(yr)}
                       for q, p, yr in zip(Q, py_int, df["YEAR"])]},
          open(HERE / "flood_model.json", "w"), indent=1)

# ------------------------------------------------------------ 5. report
def row(name, s):
    return (f"  {name:<10} acc {s['acc']:.4f}  prec {s['prec']:.4f}  rec {s['rec']:.4f}  F1 {s['f1']:.4f}"
            f"   [[TN {s['tn']}, FP {s['fp']}], [FN {s['fn']}, TP {s['tp']}]]")


def span(d): return f"{int(d['YEAR'].iloc[0])}-{int(d['YEAR'].iloc[-1])}"


lines = [
    "FLOOD CLASSIFIER - training and evaluation report",
    f"Dataset: Kerala monthly rainfall 1901-2018 (smaranjitghose/floodater, MIT); {n_raw} rows, {n} usable (1901 lost to the lag feature)",
    f"Target: FLOODS == YES -> class 1 ({int(df['flood'].sum())} of {n} years)",
    f"Label check: 'ANNUAL RAINFALL > {best_t}' reproduces the label in {len(df) - leak_err} of {n} years (checked on full data),",
    "  so ANNUAL RAINFALL and YEAR are excluded from the inputs (target leakage).",
    f"Candidate inputs: 12 monthly totals (mm) + PREV_JJAS (previous year's Jun-Sep total, mm); top {N_FEATURES} by ANOVA F on TRAIN only",
    f"Selected features (fixed order x0..x{N_FEATURES - 1}): {feats}",
    f"Scale: floor(mm x {SCALE}) -> unsigned 16-bit (largest value used {int(Q.max())} of {MAX_INPUT})",
    "",
    "Chronological split (no shuffling):",
    f"  train {span(tr)} ({len(tr)} yrs, {ytr.mean():.0%} flood)   validation {span(va)} ({len(va)} yrs, {yva.mean():.0%} flood)"
    f"   test {span(te)} ({len(te)} yrs, {yte.mean():.0%} flood)",
    "",
    "Depth tuning on validation (selection rule: highest F1, ties -> shallower):",
]
for d in DEPTHS:
    lines.append(row(f"depth {d}", val[d]) + ("   <- chosen" if d == depth else ""))
lines += [
    "",
    f"Chosen model: DecisionTreeClassifier(max_depth={depth}); depth {tree.get_depth()}, {tree.get_n_leaves()} leaves",
    "Final results (rows = actual, cols = predicted):",
    row("train", tr_s), row("validation", val[depth]), row("TEST", te_s),
    f"  test always-predict-majority baseline accuracy: {max(yte.mean(), 1 - yte.mean()):.4f}",
    f"  test set is only {len(yte)} years ({int(yte.sum())} flood years): treat these numbers as indicative, not precise",
    "",
    f"Integer model (floor(value x {SCALE})): float vs integer predictions differ on {int_mismatch} of {n} years",
    "Integer thresholds (go left when input <= threshold):",
]
for i, n_ in enumerate(nodes):
    if not n_["leaf"]:
        lines.append(f"  node {i}: x{n_['feat']} ({feats[n_['feat']]}) <= {n_['thr_int']}   [{n_['thr_int'] / SCALE:.1f} mm]")
(HERE / "metrics.txt").write_text("\n".join(lines) + "\n")
print("\n".join(lines))
