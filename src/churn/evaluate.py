"""Evaluate the trained model on the holdout set.

Usage: python -m churn.evaluate --artifacts artifacts --out metrics.json
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import joblib
import pandas as pd
from sklearn.metrics import accuracy_score, f1_score, precision_score, recall_score, roc_auc_score

from churn import FEATURES, LABEL


def compute(y_true: pd.Series, proba: pd.Series, threshold: float) -> dict[str, float]:
    pred = (proba >= threshold).astype(int)
    return {
        "roc_auc": round(float(roc_auc_score(y_true, proba)), 4),
        "precision": round(float(precision_score(y_true, pred, zero_division=0)), 4),
        "recall": round(float(recall_score(y_true, pred, zero_division=0)), 4),
        "f1": round(float(f1_score(y_true, pred, zero_division=0)), 4),
        "accuracy": round(float(accuracy_score(y_true, pred)), 4),
        "threshold": threshold,
        "rows": len(y_true),
    }


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--artifacts", default="artifacts")
    ap.add_argument("--out", default="metrics.json")
    args = ap.parse_args()

    art = Path(args.artifacts)
    model = joblib.load(art / "model.joblib")  # our own artifact, produced by the previous step
    holdout = pd.read_csv(art / "holdout.csv")
    params = json.loads((art / "training.json").read_text())["params"]
    proba = pd.Series(model.predict_proba(holdout[FEATURES])[:, 1], index=holdout.index)
    metrics = compute(holdout[LABEL], proba, float(params.get("decision_threshold", 0.5)))
    Path(args.out).write_text(json.dumps(metrics, indent=2) + "\n")
    print(json.dumps(metrics))


if __name__ == "__main__":
    main()
