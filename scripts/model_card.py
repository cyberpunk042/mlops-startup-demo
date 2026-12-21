"""Write MODEL_CARD.md for the candidate model.

Usage: python scripts/model_card.py --metrics metrics.json --training artifacts/training.json \
         --schema data/schema.json --version <git-sha> --out artifacts/MODEL_CARD.md
"""

from __future__ import annotations

import argparse
import json
from datetime import UTC, datetime
from pathlib import Path

from churn import FEATURES, LABEL, SENSITIVE


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--metrics", default="metrics.json")
    ap.add_argument("--training", default="artifacts/training.json")
    ap.add_argument("--schema", default="data/schema.json")
    ap.add_argument("--version", default="dev")
    ap.add_argument("--out", default="artifacts/MODEL_CARD.md")
    ap.add_argument("--extra", action="append", default=[], help="extra Markdown file to append")
    a = ap.parse_args()

    metrics = json.loads(Path(a.metrics).read_text())
    training = json.loads(Path(a.training).read_text())
    schema = json.loads(Path(a.schema).read_text())
    metric_rows = "\n".join(f"| {k} | {v} |" for k, v in metrics.items())
    params = json.dumps(training["params"], indent=2)

    card = f"""# Model card — churn classifier `{a.version}`

Generated {datetime.now(UTC).strftime("%Y-%m-%d %H:%M UTC")} by CI from the training run of
commit `{a.version}`.

## Intended use
Rank existing customers by probability of cancelling within the next billing cycle, so that the
retention team can prioritise outreach. **Not** for pricing, credit or any decision that is
taken without a human in the loop.

## Data
- Training rows: {training["rows_train"]}; held-out evaluation rows: {training["rows_holdout"]}
- Features: {", ".join(f"`{f}`" for f in FEATURES)}
- Label: `{LABEL}`
- Sensitive attribute `{SENSITIVE}` is **excluded** from the features; it is kept in the data
  only to measure fairness.
- Data contract: {schema["description"]}

## Evaluation (held-out set, decision threshold {metrics.get("threshold", 0.5)})
| Metric | Value |
|---|---|
{metric_rows}

## Training parameters
```json
{params}
```

## Limitations
- Trained on historical behaviour; a change in pricing or product invalidates it.
- Probabilities are not calibrated per segment; compare customers, don't read them as rates.
"""
    for extra in a.extra:
        card += "\n" + Path(extra).read_text()
    Path(a.out).parent.mkdir(parents=True, exist_ok=True)
    Path(a.out).write_text(card)
    print(f"wrote {a.out}")


if __name__ == "__main__":
    main()
