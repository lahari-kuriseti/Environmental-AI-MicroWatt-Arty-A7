#!/usr/bin/env python3
from __future__ import annotations
import argparse, json, math, sys
from pathlib import Path
import joblib, numpy as np, pandas as pd, sklearn

def scale_params(col: str) -> tuple[float, int]:
    if col in ("doy_cos", "doy_sin"):
        return 1.0, 1000
    if col == "temp_c":
        return 50.0, 100
    return 0.0, 100

def quantize_df(df: pd.DataFrame, feats: list[str], clip_stats: dict | None = None) -> np.ndarray:
    cols = []
    for c in feats:
        off, sc = scale_params(c)
        raw = np.rint((df[c].to_numpy(dtype=float) + off) * sc)
        if clip_stats is not None:
            s = clip_stats.setdefault(c, {"min": np.inf, "max": -np.inf, "clipped": 0})
            s["min"] = min(s["min"], float(raw.min()))
            s["max"] = max(s["max"], float(raw.max()))
            s["clipped"] += int(((raw < 0) | (raw > 65535)).sum())
        cols.append(np.clip(raw, 0, 65535).astype(np.uint16))
    return np.column_stack(cols)

def quantize_thresholds(tree_, feats: list[str]) -> np.ndarray:
    out = np.zeros(tree_.node_count, dtype=np.int64)
    for i in range(tree_.node_count):
        f = int(tree_.feature[i])
        if f < 0:
            continue
        off, sc = scale_params(feats[f])
        out[i] = max(0, min(65535, int(math.floor((float(tree_.threshold[i]) + off) * sc))))
    return out

def predict_quantized(tree_, q_x: np.ndarray, q_thr: np.ndarray) -> np.ndarray:
    preds = np.zeros(len(q_x), dtype=int)
    for r in range(len(q_x)):
        node = 0
        while tree_.children_left[node] != tree_.children_right[node]:
            f, t = int(tree_.feature[node]), int(q_thr[node])
            node = int(tree_.children_left[node]) if int(q_x[r, f]) <= t else int(tree_.children_right[node])
        preds[r] = int(np.argmax(tree_.value[node][0]))
    return preds

def emit_tree(tree_, q_thr: np.ndarray, node: int = 0, indent: str = "    ") -> list[str]:
    if tree_.children_left[node] == tree_.children_right[node]:
        return [f'{indent}risk_comb <= "{int(np.argmax(tree_.value[node][0])):02b}";']
    f, t = int(tree_.feature[node]), int(q_thr[node])
    return (
        [f"{indent}if in_reg({f}) <= {t} then"]
        + emit_tree(tree_, q_thr, int(tree_.children_left[node]), indent + "  ")
        + [f"{indent}else"]
        + emit_tree(tree_, q_thr, int(tree_.children_right[node]), indent + "  ")
        + [f"{indent}end if;"]
    )

def build_vhdl(tree_, q_thr: np.ndarray, n_in: int) -> str:
    ports = "\n".join(f"    in{i}   : in unsigned(15 downto 0);" for i in range(n_in))
    caps = "\n".join(f"          in_reg({i}) <= in{i};" for i in range(n_in))
    tree_block = "\n".join(emit_tree(tree_, q_thr))
    return f'''library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity wildfire_ai is
  port (
    clk   : in std_logic;
    rst   : in std_logic;
    start : in std_logic;
{ports}
    risk : out unsigned(1 downto 0);
    done : out std_logic
  );
end entity wildfire_ai;

architecture rtl of wildfire_ai is
  type input_vec_t is array (0 to {n_in - 1}) of unsigned(15 downto 0);
  signal in_reg    : input_vec_t := (others => (others => '0'));
  signal risk_comb : unsigned(1 downto 0) := "00";
  signal risk_reg  : unsigned(1 downto 0) := "00";
  signal done_reg  : std_logic := '0';
  signal busy_q    : std_logic := '0';
begin
  risk <= risk_reg;
  done <= done_reg;

  tree_eval : process(in_reg)
  begin
    risk_comb <= "00";
{tree_block}
  end process tree_eval;

  seq_proc : process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        in_reg   <= (others => (others => '0'));
        risk_reg <= "00";
        done_reg <= '0';
        busy_q   <= '0';
      else
        done_reg <= '0';
        busy_q   <= '0';
        if start = '1' then
{caps}
          busy_q <= '1';
        end if;
        if busy_q = '1' then
          risk_reg <= risk_comb;
          done_reg <= '1';
        end if;
      end if;
    end if;
  end process seq_proc;
end architecture rtl;
'''

def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", default="models/wildfire_dt.joblib")
    ap.add_argument("--data-dir", default="data/clean")
    ap.add_argument("--vhdl-out", default="vhdl/wildfire_ai.vhdl")
    ap.add_argument("--vectors-out", default="vectors/test_vectors.csv")
    ap.add_argument("--tree-json", default="models/wildfire_tree.json")
    args = ap.parse_args()

    bundle = joblib.load(args.model)
    clf, feats = bundle["model"], bundle["features"]
    tree_ = clf.tree_
    print(f"scikit-learn now: {sklearn.__version__} | model saved with: {bundle.get('sklearn_version', 'unknown')}")

    q_thr = quantize_thresholds(tree_, feats)
    bad_total, clip_stats, test_q, test_pred = 0, {}, None, None
    for split in ("train_12", "val_12", "test_12"):
        d = pd.read_csv(Path(args.data_dir) / f"{split}.csv")
        qx = quantize_df(d, feats, clip_stats)
        fp = clf.predict(d[feats])
        qp = predict_quantized(tree_, qx, q_thr)
        bad = int(np.sum(fp != qp))
        bad_total += bad
        print(f"{split:8s} rows={len(d):5d} float-vs-quantized mismatches: {bad}")
        if split == "test_12":
            test_q, test_pred = qx, qp

    print("\nuint16 range check (raw quantized value before clipping):")
    for c in feats:
        s = clip_stats[c]
        flag = "  <-- CLIPPED" if s["clipped"] else ""
        print(f"  {c:18s} min={s['min']:9.0f} max={s['max']:9.0f} clipped={s['clipped']}{flag}")

    vhdl_path = Path(args.vhdl_out)
    vhdl_path.parent.mkdir(parents=True, exist_ok=True)
    vhdl_path.write_text(build_vhdl(tree_, q_thr, len(feats)), encoding="utf-8")

    vec = pd.DataFrame(test_q, columns=[f"in{i}" for i in range(len(feats))])
    vec["expected_risk"] = test_pred.astype(int)
    Path(args.vectors_out).parent.mkdir(parents=True, exist_ok=True)
    vec.to_csv(args.vectors_out, index=False)

    nodes = []
    for i in range(tree_.node_count):
        leaf = tree_.children_left[i] == tree_.children_right[i]
        nodes.append({
            "id": i,
            "feature": None if leaf else feats[int(tree_.feature[i])],
            "threshold_float": None if leaf else float(tree_.threshold[i]),
            "threshold_uint16": None if leaf else int(q_thr[i]),
            "left": None if leaf else int(tree_.children_left[i]),
            "right": None if leaf else int(tree_.children_right[i]),
            "class": int(np.argmax(tree_.value[i][0])) if leaf else None,
        })
    Path(args.tree_json).write_text(json.dumps({"features": feats, "nodes": nodes}, indent=1), encoding="utf-8")

    print(f"\nWrote {vhdl_path}, {args.vectors_out} ({len(vec)} vectors), {args.tree_json}")
    if bad_total:
        print(f"WARNING: {bad_total} float-vs-quantized mismatches in total")
        sys.exit(1)

if __name__ == "__main__":
    main()
