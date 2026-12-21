"""Load training data and enforce the data contract in data/schema.json.

Usage: python -m churn.data data/train.csv data/schema.json
Exit code 1 and one line per violation when the contract is broken.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

import pandas as pd


def load(path: str | Path) -> pd.DataFrame:
    return pd.read_csv(path, dtype={"customer_id": "string"})


def _check_column(name: str, spec: dict, col: pd.Series) -> list[str]:
    errors: list[str] = []
    values = col.dropna()
    kind = spec["type"]
    if kind == "integer":
        if not pd.api.types.is_integer_dtype(values) and not (values % 1 == 0).all():
            errors.append(f"{name}: expected integers")
    elif kind == "number":
        if not pd.api.types.is_numeric_dtype(values):
            errors.append(f"{name}: expected numbers")
    elif kind == "category":
        unknown = sorted(set(values.astype(str)) - set(spec["values"]))
        if unknown:
            errors.append(f"{name}: unexpected categories {unknown[:5]}")
    if kind in {"integer", "number"} and pd.api.types.is_numeric_dtype(values) and len(values):
        if "min" in spec and values.min() < spec["min"]:
            errors.append(f"{name}: minimum {values.min()} < {spec['min']}")
        if "max" in spec and values.max() > spec["max"]:
            errors.append(f"{name}: maximum {values.max()} > {spec['max']}")
    if spec.get("unique") and col.duplicated().any():
        errors.append(f"{name}: {int(col.duplicated().sum())} duplicate values")
    return errors


def validate(df: pd.DataFrame, schema: dict) -> list[str]:
    """Return every contract violation (empty list = valid)."""
    errors: list[str] = []
    missing = sorted(set(schema["columns"]) - set(df.columns))
    if missing:
        return [f"missing columns: {missing}"]
    if len(df) < schema["min_rows"]:
        errors.append(f"rows: {len(df)} < {schema['min_rows']}")
    for name, spec in schema["columns"].items():
        null_fraction = float(df[name].isna().mean())
        if null_fraction > schema["max_null_fraction"]:
            errors.append(f"{name}: {null_fraction:.1%} nulls > {schema['max_null_fraction']:.1%}")
        errors.extend(_check_column(name, spec, df[name]))
    label = schema["label"]
    rate = float(df[label].mean())
    bounds = schema["label_rate"]
    if not bounds["min"] <= rate <= bounds["max"]:
        low, high = bounds["min"], bounds["max"]
        errors.append(f"{label}: positive rate {rate:.3f} outside [{low}, {high}]")
    return errors


def main(argv: list[str]) -> int:
    data_path, schema_path = argv[1], argv[2]
    df = load(data_path)
    errors = validate(df, json.loads(Path(schema_path).read_text()))
    for e in errors:
        print(f"::error title=data-contract::{e}")
    if not errors:
        print(f"Data contract OK: {len(df)} rows, {df.shape[1]} columns")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
