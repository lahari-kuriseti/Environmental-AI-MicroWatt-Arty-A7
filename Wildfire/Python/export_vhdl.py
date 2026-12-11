from __future__ import annotations

import argparse
import math
from pathlib import Path
from typing import List

import joblib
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


def quantize_features_df(df: pd.DataFrame, temp_offset_c: float = 50.0, scale: int = 100) -> np.ndarray:
    q_cols = []
    for idx, col in enumerate(FEATURE_COLUMNS):
        vals = pd.to_numeric(df[col], errors="coerce").to_numpy(dtype=float)
        if idx == 0:
            vals = (vals + temp_offset_c) * scale
        else:
            vals = vals * scale
        q_int = np.clip(np.rint(vals), 0, 65535).astype(np.uint16)
        q_cols.append(q_int)
    return np.column_stack(q_cols)


def quantize_threshold(feature_idx: int, raw_threshold: float, temp_offset_c: float = 50.0, scale: int = 100) -> int:
    shifted = raw_threshold + temp_offset_c if feature_idx == 0 else raw_threshold
    q_thresh = math.floor(shifted * scale)
    return max(0, min(65535, int(q_thresh)))


def predict_quantized_tree(tree_, q_X: np.ndarray, q_thresholds: np.ndarray) -> np.ndarray:
    features = tree_.feature
    children_left = tree_.children_left
    children_right = tree_.children_right
    value = tree_.value

    preds = np.zeros(len(q_X), dtype=int)
    for row_idx in range(len(q_X)):
        node = 0
        while children_left[node] != children_right[node]:
            f_idx = int(features[node])
            t_val = int(q_thresholds[node])
            if int(q_X[row_idx, f_idx]) <= t_val:
                node = int(children_left[node])
            else:
                node = int(children_right[node])
        preds[row_idx] = int(np.argmax(value[node][0]))
    return preds


def emit_tree_vhdl(tree_, q_thresholds: np.ndarray, node: int = 0, indent: str = "        ") -> List[str]:
    children_left = tree_.children_left
    children_right = tree_.children_right
    features = tree_.feature
    value = tree_.value

    if children_left[node] == children_right[node]:
        cls_id = int(np.argmax(value[node][0]))
        return [f'{indent}risk_comb <= "{cls_id:02b}";']

    f_idx = int(features[node])
    t_val = int(q_thresholds[node])
    left_id = int(children_left[node])
    right_id = int(children_right[node])

    lines: List[str] = []
    lines.append(f"{indent}if in_reg({f_idx}) <= {t_val} then")
    lines.extend(emit_tree_vhdl(tree_, q_thresholds, left_id, indent + "    "))
    lines.append(f"{indent}else")
    lines.extend(emit_tree_vhdl(tree_, q_thresholds, right_id, indent + "    "))
    lines.append(f"{indent}end if;")
    return lines


def write_wildfire_vhdl(tree_, q_thresholds: np.ndarray, out_vhdl: Path) -> None:
    tree_lines = emit_tree_vhdl(tree_, q_thresholds, node=0, indent="        ")
    tree_block = "\n".join(tree_lines)

    vhdl_code = f"""library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity wildfire_ai is
    port (
        clk   : in  std_logic;
        rst   : in  std_logic;
        start : in  std_logic;
        in0   : in  unsigned(15 downto 0);
        in1   : in  unsigned(15 downto 0);
        in2   : in  unsigned(15 downto 0);
        in3   : in  unsigned(15 downto 0);
        in4   : in  unsigned(15 downto 0);
        in5   : in  unsigned(15 downto 0);
        risk  : out unsigned(1 downto 0);
        done  : out std_logic
    );
end entity wildfire_ai;

architecture rtl of wildfire_ai is
    type input_vec_t is array (0 to 5) of unsigned(15 downto 0);
    signal in_reg    : input_vec_t := (others => (others => '0'));
    signal risk_comb : unsigned(1 downto 0) := "00";
    signal risk_reg  : unsigned(1 downto 0) := "00";
    signal done_reg  : std_logic := '0';
    signal busy_q    : std_logic := '0';
begin
    risk <= risk_reg;
    done <= done_reg;

    -- Combinational decision-tree evaluation over captured input registers
    tree_eval : process(in_reg)
    begin
        risk_comb <= "00";
{tree_block}
    end process tree_eval;

    -- Stage 1: capture inputs on start; Stage 2: capture settled risk_comb & pulse done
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
                    in_reg(0) <= in0;
                    in_reg(1) <= in1;
                    in_reg(2) <= in2;
                    in_reg(3) <= in3;
                    in_reg(4) <= in4;
                    in_reg(5) <= in5;
                    busy_q    <= '1';
                end if;

                if busy_q = '1' then
                    risk_reg <= risk_comb;
                    done_reg <= '1';
                end if;
            end if;
        end if;
    end process seq_proc;
end architecture rtl;
"""
    out_vhdl.parent.mkdir(parents=True, exist_ok=True)
    out_vhdl.write_text(vhdl_code, encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description="Quantize trained Decision Tree and export wildfire_ai.vhdl + test vectors.")
    parser.add_argument("--model", default="models/wildfire_dt.joblib")
    parser.add_argument("--test-csv", default="data/clean/test.csv")
    parser.add_argument("--vhdl-out", default="vhdl/wildfire_ai.vhdl")
    parser.add_argument("--vectors-out", default="vectors/test_vectors.csv")
    parser.add_argument("--scale", type=int, default=100)
    parser.add_argument("--temp-offset", type=float, default=50.0)
    args = parser.parse_args()

    bundle = joblib.load(args.model)
    clf = bundle["model"]
    tree_ = clf.tree_

    q_thresholds = np.array(
        [
            quantize_threshold(int(tree_.feature[i]), float(tree_.threshold[i]), args.temp_offset, args.scale)
            for i in range(tree_.node_count)
        ],
        dtype=np.uint16,
    )

    write_wildfire_vhdl(tree_, q_thresholds, Path(args.vhdl_out))

    test_df = pd.read_csv(args.test_csv)
    q_X = quantize_features_df(test_df, temp_offset_c=args.temp_offset, scale=args.scale)
    float_preds = clf.predict(test_df[FEATURE_COLUMNS])
    q_preds = predict_quantized_tree(tree_, q_X, q_thresholds)

    mismatches = int(np.sum(float_preds != q_preds))
    print(f"Exported VHDL to: {args.vhdl_out}")
    print(f"Test rows: {len(test_df)} | Float-vs-quantized tree mismatches: {mismatches}")

    vec_df = pd.DataFrame(q_X, columns=["in0", "in1", "in2", "in3", "in4", "in5"])
    vec_df["expected_risk"] = q_preds.astype(int)
    vec_path = Path(args.vectors_out)
    vec_path.parent.mkdir(parents=True, exist_ok=True)
    vec_df.to_csv(vec_path, index=False)
    print(f"Exported test vectors to: {vec_path}")


if __name__ == "__main__":
    main()
