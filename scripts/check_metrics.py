"""Release gate: candidate metrics vs. absolute floors and the production baseline.

Usage: python scripts/check_metrics.py metrics.json metrics/baseline.json metrics/thresholds.json

Prints a Markdown table (also appended to $GITHUB_STEP_SUMMARY when set).
Exit 0 = releasable, 1 = blocked, 2 = unreadable input.
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

Row = list[str]


def evaluate(candidate: dict, baseline: dict | None, thresholds: dict) -> tuple[bool, list[Row]]:
    rows: list[Row] = []
    ok = True
    metrics = sorted(set(thresholds["floors"]) | set(thresholds["max_regression"]))
    for m in metrics:
        value = candidate.get(m)
        if value is None:
            rows.append([m, "missing", "", "", "❌"])
            ok = False
            continue
        checks: list[bool] = []
        floor = thresholds["floors"].get(m)
        if floor is not None:
            checks.append(value >= floor)
        base = (baseline or {}).get(m)
        allowed = thresholds["max_regression"].get(m)
        delta = ""
        if base is not None:
            delta = f"{value - base:+.4f}"
            if allowed is not None:
                checks.append(value >= base - allowed)
        passed = all(checks)
        ok &= passed
        rows.append(
            [
                m,
                f"{value:.4f}",
                "" if base is None else f"{base:.4f} ({delta})",
                " · ".join(
                    s
                    for s in [
                        f"≥ {floor}" if floor is not None else "",
                        f"drop ≤ {allowed}" if allowed is not None and base is not None else "",
                    ]
                    if s
                ),
                "✅" if passed else "❌",
            ]
        )
    return ok, rows


def render(ok: bool, rows: list[Row]) -> str:
    lines = [
        f"### Model gate: {'PASS' if ok else 'BLOCKED'}",
        "",
        "| Metric | Candidate | Production (Δ) | Rule | |",
        "|---|---|---|---|---|",
    ]
    lines += ["| " + " | ".join(r) + " |" for r in rows]
    return "\n".join(lines) + "\n"


def main(argv: list[str]) -> int:
    try:
        candidate = json.loads(Path(argv[1]).read_text())
        baseline_path = Path(argv[2])
        baseline = json.loads(baseline_path.read_text()) if baseline_path.exists() else None
        thresholds = json.loads(Path(argv[3]).read_text())
    except (IndexError, OSError, json.JSONDecodeError) as exc:
        print(f"::error title=model-gate::cannot read inputs: {exc}")
        return 2
    ok, rows = evaluate(candidate, baseline, thresholds)
    report = render(ok, rows)
    print(report)
    if summary := os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(summary, "a", encoding="utf-8") as fh:
            fh.write(report)
    if baseline is None:
        print("::warning title=model-gate::no production baseline; only absolute floors applied")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
