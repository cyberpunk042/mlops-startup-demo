"""HTTP inference service.

MODEL_PATH=artifacts/model.joblib uvicorn churn.serve:app --port 8080
"""

from __future__ import annotations

import json
import os
import sys
from functools import lru_cache
from typing import Literal

import joblib
import pandas as pd
from fastapi import FastAPI
from pydantic import BaseModel, Field

from churn import FEATURES

MODEL_VERSION = os.environ.get("MODEL_VERSION", "dev")

app = FastAPI(title="churn", version=MODEL_VERSION)


class Customer(BaseModel):
    tenure_months: int = Field(ge=0, le=120)
    monthly_charges: float = Field(ge=0, le=500)
    support_tickets: int = Field(ge=0, le=100)
    contract: Literal["monthly", "annual", "two_year"]
    region: Literal["na", "eu", "apac"]


class Prediction(BaseModel):
    churn_probability: float
    model_version: str


@lru_cache(maxsize=1)
def model():
    # The model file is baked into the image at build time from CI's own
    # training artifact; it is never loaded from user input.
    return joblib.load(os.environ.get("MODEL_PATH", "artifacts/model.joblib"))


@app.get("/health")
def health() -> dict[str, str]:
    model()
    return {"status": "ok", "model_version": MODEL_VERSION}


@app.post("/predict")
def predict(customers: list[Customer]) -> list[Prediction]:
    frame = pd.DataFrame([c.model_dump() for c in customers], columns=FEATURES)
    proba = [round(float(p), 4) for p in model().predict_proba(frame)[:, 1]]
    for customer, probability in zip(customers, proba, strict=True):
        log_prediction(customer, probability)
    return [Prediction(churn_probability=p, model_version=MODEL_VERSION) for p in proba]


def log_prediction(customer: Customer, probability: float) -> None:
    """One structured line per prediction on stdout.

    Cloud Run turns a JSON line into the log entry's ``jsonPayload``; the
    infrastructure routes entries with ``event == "prediction"`` to BigQuery,
    where they become the record of what the model saw and answered. The
    request carries no customer identifier, so neither does the log. Field
    types never change: BigQuery fixes a table's schema from its first entry.
    """
    entry = {
        "severity": "INFO",
        "message": "prediction",
        "event": "prediction",
        "model_version": MODEL_VERSION,
        "features": customer.model_dump(),
        "churn_probability": probability,
    }
    print(json.dumps(entry), file=sys.stdout, flush=True)
