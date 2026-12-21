"""Train the churn model.

Usage: python -m churn.train --data data/train.csv --params params.yaml --out artifacts
Writes artifacts/model.joblib and artifacts/holdout.csv (rows never seen in training).
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import joblib
import yaml
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.model_selection import train_test_split
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler

from churn import FEATURES, FEATURES_CATEGORICAL, FEATURES_NUMERIC, LABEL
from churn.data import load


def build_pipeline(params: dict) -> Pipeline:
    pre = ColumnTransformer(
        [
            ("num", StandardScaler(), FEATURES_NUMERIC),
            ("cat", OneHotEncoder(handle_unknown="ignore"), FEATURES_CATEGORICAL),
        ]
    )
    model = HistGradientBoostingClassifier(random_state=params["seed"], **params["model"])
    return Pipeline([("pre", pre), ("model", model)])


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", default="data/train.csv")
    ap.add_argument("--params", default="params.yaml")
    ap.add_argument("--out", default="artifacts")
    args = ap.parse_args()

    params = yaml.safe_load(Path(args.params).read_text())
    df = load(args.data)
    train, holdout = train_test_split(
        df, test_size=params["holdout_fraction"], random_state=params["seed"], stratify=df[LABEL]
    )
    pipeline = build_pipeline(params).fit(train[FEATURES], train[LABEL])

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    joblib.dump(pipeline, out / "model.joblib")
    holdout.to_csv(out / "holdout.csv", index=False)
    summary = {"rows_train": len(train), "rows_holdout": len(holdout), "params": params}
    (out / "training.json").write_text(json.dumps(summary, indent=2))
    print(f"Trained on {len(train)} rows; holdout {len(holdout)} rows → {out}/")


if __name__ == "__main__":
    main()
