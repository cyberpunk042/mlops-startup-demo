import json
from pathlib import Path

import pytest

from churn.data import validate
from scripts.make_synthetic_data import generate

SCHEMA = json.loads((Path(__file__).parents[1] / "data" / "schema.json").read_text())


@pytest.fixture(scope="module")
def frame():
    return generate(rows=1500, seed=1)


def test_generated_data_meets_contract(frame):
    assert validate(frame, SCHEMA) == []


def test_detects_out_of_range_and_unknown_category(frame):
    bad = frame.copy()
    bad.loc[0, "tenure_months"] = -3
    bad.loc[1, "contract"] = "lifetime"
    errors = validate(bad, SCHEMA)
    assert any("tenure_months: minimum" in e for e in errors)
    assert any("contract: unexpected categories" in e for e in errors)


def test_detects_missing_column_and_duplicates(frame):
    assert validate(frame.drop(columns=["region"]), SCHEMA)[0].startswith("missing columns")
    dup = frame.copy()
    dup.loc[1, "customer_id"] = dup.loc[0, "customer_id"]
    assert any("duplicate" in e for e in validate(dup, SCHEMA))


def test_detects_label_imbalance(frame):
    skewed = frame.copy()
    skewed["churned"] = 0
    assert any("positive rate" in e for e in validate(skewed, SCHEMA))
