from scripts.check_metrics import evaluate

THRESHOLDS = {
    "floors": {"roc_auc": 0.75, "recall": 0.55},
    "max_regression": {"roc_auc": 0.01},
}


def test_passes_above_floor_and_within_regression():
    ok, _ = evaluate({"roc_auc": 0.80, "recall": 0.6}, {"roc_auc": 0.805}, THRESHOLDS)
    assert ok


def test_blocks_regression_versus_production():
    ok, rows = evaluate({"roc_auc": 0.79, "recall": 0.6}, {"roc_auc": 0.81}, THRESHOLDS)
    assert not ok
    assert [r[0] for r in rows if r[-1] == "❌"] == ["roc_auc"]


def test_blocks_below_floor_even_without_baseline():
    ok, _ = evaluate({"roc_auc": 0.70, "recall": 0.6}, None, THRESHOLDS)
    assert not ok


def test_missing_metric_blocks():
    ok, _ = evaluate({"roc_auc": 0.9}, None, THRESHOLDS)
    assert not ok
