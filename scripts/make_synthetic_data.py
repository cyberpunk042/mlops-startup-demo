"""Generate a reproducible synthetic churn dataset (for demos and tests).

Usage: python scripts/make_synthetic_data.py --rows 5000 --seed 7 --out data/train.csv
       [--drift 0.0]   shift the population, 0.0 to 0.3 (used to demonstrate drift detection)
"""

from __future__ import annotations

import argparse

import numpy as np
import pandas as pd


def generate(rows: int, seed: int, drift: float = 0.0) -> pd.DataFrame:
    if not 0.0 <= drift <= 0.3:
        raise ValueError(f"drift must be within [0, 0.3], got {drift}")
    rng = np.random.default_rng(seed)
    contract_p = [0.55 + drift / 2, 0.3, 0.15 - drift / 2]
    contract = rng.choice(["monthly", "annual", "two_year"], rows, p=contract_p)
    region = rng.choice(["na", "eu", "apac"], rows, p=[0.45, 0.35, 0.20])
    age_band = rng.choice(["18-29", "30-49", "50+"], rows, p=[0.3, 0.45, 0.25])
    tenure = np.clip(rng.gamma(2.0, 12.0 * (1 - drift), rows), 0, 120).round().astype(int)
    charges = np.clip(rng.normal(70 + 20 * drift, 25, rows), 5, 500).round(2)
    tickets = np.clip(rng.poisson(1.5 + 2 * drift, rows), 0, 100)
    logit = (
        -1.2
        - 0.05 * tenure
        + 0.02 * (charges - 70)
        + 0.35 * tickets
        + np.select([contract == "monthly", contract == "annual"], [1.1, -0.2], -1.0)
        + rng.normal(0, 0.6, rows)
    )
    signal = 2.0  # realistic separability: AUC ≈ 0.85 for a gradient-boosted model
    churned = (rng.random(rows) < 1 / (1 + np.exp(-signal * logit))).astype(int)
    return pd.DataFrame(
        {
            "customer_id": [f"c{seed:03d}-{i:06d}" for i in range(rows)],
            "tenure_months": tenure,
            "monthly_charges": charges,
            "support_tickets": tickets,
            "contract": contract,
            "region": region,
            "age_band": age_band,
            "churned": churned,
        }
    )


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--rows", type=int, default=5000)
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--drift", type=float, default=0.0)
    ap.add_argument("--out", default="data/train.csv")
    a = ap.parse_args()
    generate(a.rows, a.seed, a.drift).to_csv(a.out, index=False)
    print(f"wrote {a.rows} rows to {a.out}")


if __name__ == "__main__":
    main()
