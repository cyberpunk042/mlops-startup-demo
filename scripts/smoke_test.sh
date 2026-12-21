#!/usr/bin/env bash
# Smoke test a deployed model revision: health, one prediction, input validation.
#
#   scripts/smoke_test.sh BASE_URL
set -euo pipefail

url="${1:?usage: smoke_test.sh BASE_URL}"
url="${url%/}"
attempts="${SMOKE_ATTEMPTS:-10}"

for ((i = 1; i <= attempts; i++)); do
  if curl -fsS --max-time 10 "${url}/health" >/dev/null; then break; fi
  ((i == attempts)) && { echo "::error title=smoke::/health never became ready"; exit 1; }
  sleep "${SMOKE_DELAY_SECONDS:-6}"
done
echo "ok   /health"

body='[{"tenure_months":3,"monthly_charges":95,"support_tickets":5,"contract":"monthly","region":"eu"}]'
p="$(curl -fsS --max-time 10 -H 'content-type: application/json' -d "$body" "${url}/predict" \
  | jq -er '.[0].churn_probability')"
awk -v p="$p" 'BEGIN { exit !(p >= 0 && p <= 1) }' \
  || { echo "::error title=smoke::probability out of range: ${p}"; exit 1; }
echo "ok   /predict → ${p}"

code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 -H 'content-type: application/json' \
  -d '[{"tenure_months":-1}]' "${url}/predict")"
[[ "$code" == "422" ]] || { echo "::error title=smoke::invalid input returned ${code}, expected 422"; exit 1; }
echo "ok   invalid input → 422"
