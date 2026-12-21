import pytest
from fastapi.testclient import TestClient

from churn.train import build_pipeline
from scripts.make_synthetic_data import generate


@pytest.fixture(scope="module")
def client(tmp_path_factory, monkeypatch_module):
    import joblib

    from churn import FEATURES, LABEL

    df = generate(rows=1200, seed=3)
    params = {"seed": 0, "model": {"max_iter": 50}}
    path = tmp_path_factory.mktemp("model") / "model.joblib"
    joblib.dump(build_pipeline(params).fit(df[FEATURES], df[LABEL]), path)
    monkeypatch_module.setenv("MODEL_PATH", str(path))
    from churn import serve

    serve.model.cache_clear()
    return TestClient(serve.app)


@pytest.fixture(scope="module")
def monkeypatch_module():
    with pytest.MonkeyPatch.context() as mp:
        yield mp


def test_health(client):
    assert client.get("/health").json()["status"] == "ok"


def test_predict_returns_probability(client):
    body = [
        {
            "tenure_months": 2,
            "monthly_charges": 99.0,
            "support_tickets": 6,
            "contract": "monthly",
            "region": "eu",
        },
        {
            "tenure_months": 70,
            "monthly_charges": 40.0,
            "support_tickets": 0,
            "contract": "two_year",
            "region": "na",
        },
    ]
    out = client.post("/predict", json=body).json()
    assert len(out) == 2
    assert out[0]["churn_probability"] > out[1]["churn_probability"]


def test_rejects_invalid_input(client):
    bad = [
        {
            "tenure_months": -1,
            "monthly_charges": 1,
            "support_tickets": 0,
            "contract": "monthly",
            "region": "eu",
        }
    ]
    assert client.post("/predict", json=bad).status_code == 422


def test_each_prediction_is_logged_as_one_json_line(client, capsys):
    import json

    body = [
        {
            "tenure_months": 5,
            "monthly_charges": 80.0,
            "support_tickets": 2,
            "contract": "monthly",
            "region": "apac",
        }
    ]
    capsys.readouterr()
    out = client.post("/predict", json=body).json()
    lines = [
        json.loads(line) for line in capsys.readouterr().out.splitlines() if line.startswith("{")
    ]
    assert len(lines) == 1
    entry = lines[0]
    assert entry["event"] == "prediction"
    assert entry["severity"] == "INFO"
    assert entry["features"] == body[0]
    assert entry["churn_probability"] == out[0]["churn_probability"]
    assert isinstance(entry["features"]["monthly_charges"], float)


def test_rejected_input_is_not_logged(client, capsys):
    capsys.readouterr()
    client.post("/predict", json=[{"tenure_months": -1}])
    assert '"event": "prediction"' not in capsys.readouterr().out
