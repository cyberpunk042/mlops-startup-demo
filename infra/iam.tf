# -----------------------------------------------------------------------------
# Identities. Two service accounts with one job each:
#   runtime   what the service runs as; no roles until the code needs one
#   deployer  what the pipeline deploys with; can push images and roll out
#             revisions of this service, nothing else
# -----------------------------------------------------------------------------
resource "google_service_account" "runtime" {
  account_id   = var.runtime_account_id
  display_name = "${var.service_name} runtime"
}

resource "google_service_account" "deployer" {
  account_id   = var.deployer_account_id
  display_name = "GitHub Actions deployer (main only)"
}

# Pipeline → deployer, through Workload Identity Federation, `main` only.
resource "google_service_account_iam_member" "deployer_wif" {
  service_account_id = google_service_account.deployer.name
  role               = "roles/iam.workloadIdentityUser"
  member             = local.deploy_principal
}

# Roll out revisions. run.developer is project-wide in Google's model; it is
# the one project-level role bootstrap/ allows tf-apply to grant.
resource "google_project_iam_member" "deployer_run" {
  project = var.project_id
  role    = "roles/run.developer"
  member  = google_service_account.deployer.member
}

# Push images to this repository only.
resource "google_artifact_registry_repository_iam_member" "deployer_push" {
  repository = google_artifact_registry_repository.apps.name
  location   = google_artifact_registry_repository.apps.location
  role       = "roles/artifactregistry.writer"
  member     = google_service_account.deployer.member
}

# Deploying a revision that runs as `runtime` requires actAs on it. Granted on
# that one service account, not project-wide.
resource "google_service_account_iam_member" "deployer_acts_as_runtime" {
  service_account_id = google_service_account.runtime.name
  role               = "roles/iam.serviceAccountUser"
  member             = google_service_account.deployer.member
}

# Terraform itself creates the service with the runtime identity, so tf-apply
# needs the same actAs on the same single account.
resource "google_service_account_iam_member" "terraform_acts_as_runtime" {
  service_account_id = google_service_account.runtime.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${var.terraform_service_account}"
}
