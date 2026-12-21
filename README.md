# MLOps · Startup, run for real

This repository is the evidence that the **MLOps · Startup** example of [cyberpunk042/portfolio](https://github.com/cyberpunk042/portfolio) works end to end, on real infrastructure, by following its [tutorial](https://github.com/cyberpunk042/portfolio/blob/main/catalog/infrastructure/mlops/startup/TUTORIAL.md) step by step.

It holds exactly what the tutorial's §2 copies: the [pipeline](https://github.com/cyberpunk042/portfolio/tree/main/catalog/pipelines/mlops/startup) (`.github/workflows/ml-ci-cd.yml`, the churn model under `src/`, `scripts/`, `metrics/`, `params.yaml`, `Dockerfile`, `uv.lock`) and the [Terraform stack](https://github.com/cyberpunk042/portfolio/tree/main/catalog/infrastructure/mlops/startup) (`.github/workflows/terraform.yml`, `infra/`). It adds only the training data the tutorial generates (`data/train.csv`, 5,000 rows) and the production baseline recorded in §9 (`metrics/baseline.json`).

| | |
|---|---|
| Run on | 2026-12-21 |
| Cloud | Google Cloud, a new project (`mlops-startup-demo-jfm`), region `northamerica-northeast1` |
| Identity used by hand | A separate Google account that owns only this project, signed in for the bootstrap (§4–§6) only |
| GitHub | This public repository, on GitHub Free |
| Afterwards | The project is still running; after the last step it will be deleted, by tutorial §11, and this line updated. |

---

## 1. What ran, and what it showed

| Tutorial step | Result | Evidence |
|---|---|---|
| §2 Local checks | ✅ 13 tests passed, `Data contract OK: 5000 rows, 8 columns`, `Model gate: PASS` (no baseline yet, so only the absolute floors) | Same numbers as the pipeline's run below |
| §4 Enable the APIs | ✅ | — |
| §5 State bucket | ✅ `mlops-startup-demo-jfm-tfstate` | — |
| §6 Bootstrap, applied by hand | ✅ the existing bucket imported, 28 resources created, 1 changed, 0 destroyed | Identity pool `github`, provider condition `assertion.repository_owner_id == '144610057' && assertion.repository_id == '1505873156'` |
| §7 GitHub settings | ✅ 7 variables from the bootstrap, environments `infrastructure` and `production`, each limited to `main` | Set with `gh`, as the tutorial shows |
| §8 First push: `terraform` workflow | ❌ then ✅ (see §2 below) | [Failed: run 50843942458](https://github.com/cyberpunk042/mlops-startup-demo/actions/runs/50843942458) · [Passed: run 50845165090](https://github.com/cyberpunk042/mlops-startup-demo/actions/runs/50845165090) |
| §8 Stack outputs into GitHub | ✅ 4 more variables: `CLOUD_RUN_SERVICE`, `CLOUD_RUN_RUNTIME_SA`, `GAR_REPOSITORY`, `GCP_DEPLOY_SA` | — |
| §9 Second push: `ml-ci-cd` workflow | ✅ first try: lint and tests, data contract, train, evaluate, gate, then deploy, smoke test and traffic shift | [Run 50846261407](https://github.com/cyberpunk042/mlops-startup-demo/actions/runs/50846261407) |
| §9 Prediction log in BigQuery | ✅ the smoke test's prediction reached the table about two minutes later | The query's row, below |
| §9 Record the production baseline, by pull request | ✅ the gate compares against the baseline (Δ +0.0000); the read-only plan as `tf-plan` finds no drift | [Pull request #2](https://github.com/cyberpunk042/mlops-startup-demo/pull/2) · [Gate, run 50847357997](https://github.com/cyberpunk042/mlops-startup-demo/actions/runs/50847357997) · [Plan, run 50847358045](https://github.com/cyberpunk042/mlops-startup-demo/actions/runs/50847358045) |
| §9 Merge: the model pipeline again, now gated against production | ✅ gate against the baseline (Δ +0.0000), deploy by digest, smoke test, 100% to `churn-00004-hab`; the labels still say `managed-by: terraform` | [Run 50849415363](https://github.com/cyberpunk042/mlops-startup-demo/actions/runs/50849415363) |

### §9, the model gate (log extract)

The first run, with no baseline yet: only the absolute floors apply.

```text
### Model gate: PASS
| precision | 0.5471 |  | ≥ 0.45 | ✅ |
| recall | 0.6040 |  | ≥ 0.55 | ✅ |
| roc_auc | 0.8381 |  | ≥ 0.75 | ✅ |
##[warning]no production baseline; only absolute floors applied
```

On pull request #2, with `metrics/baseline.json` in place: the floors, plus the largest drop allowed against production.

```text
### Model gate: PASS
| precision | 0.5471 | 0.5471 (+0.0000) | ≥ 0.45 | ✅ |
| recall | 0.6040 | 0.6040 (+0.0000) | ≥ 0.55 · drop ≤ 0.03 | ✅ |
| roc_auc | 0.8381 | 0.8381 (+0.0000) | ≥ 0.75 · drop ≤ 0.01 | ✅ |
```

The training is deterministic (a fixed seed, a locked environment), so the laptop, the first run and the pull request give the same numbers.

### §9, the deploy (log extract)

```text
image: northamerica-northeast1-docker.pkg.dev/mlops-startup-demo-jfm/models/churn@sha256:33d10135fd601bb03ebbd801abf89d5740aeb139058e7833a48fef5f9e2bf26d
no_traffic: true
skip_default_labels: true
labels: commit-sha=4044993c5c3d1c0c2e9a899f6333bf06d5a4409c
CANDIDATE_URL: https://candidate---churn-jdziyujtnq-nn.a.run.app
ok   /health
ok   /predict → 0.9756
ok   invalid input → 422
REVISION: churn-00002-lon
Traffic:
  100% churn-00002-lon
```

The model image is deployed by digest, never by tag. The new revision gets no traffic until the smoke test passes on its own tagged URL: the health route, one real prediction, and one invalid request that must be refused. Then it gets all the traffic.

After the deploy, the service's labels kept `managed-by: terraform` and gained `commit-sha`, so the next plan stays clean. That confirms the label fix found by the [DevOps · Startup run](https://github.com/cyberpunk042/devops-startup-demo).

### §9, the prediction log in BigQuery

The tutorial's query, about two minutes after the smoke test's prediction:

```text
timestamp            model_version                              churn_probability
2026-12-21 16:31:09  4044993c5c3d1c0c2e9a899f6333bf06d5a4409c   0.9756
```

Each prediction writes one structured log line; a log sink copies those lines into a dataset partitioned by day, with partitions deleted after 90 days. The table appears only with the first entry, so the query fails before that, as the tutorial warns.

---

## 2. What the real run found, and how it was fixed

Static checks (lint, `terraform validate`, `terraform test`, Trivy, TFLint) had all passed. The real run still found one problem, fixed in the portfolio in [cyberpunk042/portfolio#47](https://github.com/cyberpunk042/portfolio/pull/47).

1. **The Cloud Logging service agent did not exist yet.** The first apply created 12 of its 13 resources, then failed on the last one, the grant that lets the log sink write into the dataset:

   ```text
   Error: Error applying IAM policy for Bigquery Dataset mlops-startup-demo-jfm/churn_predictions: Error creating DatasetAccess: googleapi: Error 400: IAM setPolicy failed for Dataset mlops-startup-demo-jfm:churn_predictions: Service account service-1077574296864@gcp-sa-logging.iam.gserviceaccount.com does not exist., invalid
   ```

   Google creates most service agents lazily, the first time a service needs one, and [says so](https://cloud.google.com/iam/docs/create-service-agents): you can't grant roles to service agents that don't exist yet. In a new project, nothing had made Cloud Logging create its agent before the stack tried to grant it. The bootstrap now enables the Workload Identity API, creates the agent with `google_workload_identity_service_agent`, and grants it `roles/logging.serviceAgent`, before the stack ever runs (commit `5ee110c` here). After applying the bootstrap again by hand (3 added), the push of that commit re-ran the workflow, which added the one missing grant:

   ```text
   Plan: 1 to add, 0 to change, 0 to destroy.
   google_bigquery_dataset_iam_member.sink_writer: Creation complete after 6s [… serviceAccount:service-1077574296864@gcp-sa-logging.iam.gserviceaccount.com]
   Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
   ```

   The MLOps · Scale-up stack has the same log sink in each serving project, so the same fix was ported there, once per project, with a test.

The fixes from the [DevOps · Startup run](https://github.com/cyberpunk042/devops-startup-demo) were already in place and held: the health route is `/health` (Cloud Run reserves paths ending in `z`), the deploy leaves Terraform's labels alone, and the tutorial says which GitHub plan its settings need. As there, this repository was made public, because on GitHub Free environments work only in public repositories.

---

## 3. Reproduce it

Follow the [tutorial](https://github.com/cyberpunk042/portfolio/blob/main/catalog/infrastructure/mlops/startup/TUTORIAL.md). Its §1 states the time and cost; its §11 deletes everything.
