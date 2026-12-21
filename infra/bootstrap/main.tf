data "google_project" "this" {}

# One pool for everything GitHub Actions does in this project, and one
# provider that only accepts tokens minted for this exact repository.
resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "github"
  display_name              = "GitHub Actions"
  description               = "OIDC tokens from ${var.github_repository.owner}/${var.github_repository.name}"

  depends_on = [google_project_service.this]
}

resource "google_iam_workload_identity_pool_provider" "github" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github"
  display_name                       = "GitHub Actions"

  # Numeric IDs, not names: valid for both the legacy and the immutable
  # (July 2026) `sub` formats, and immune to a freed name being re-registered.
  attribute_condition = join(" && ", [
    "assertion.repository_owner_id == '${var.github_repository.owner_id}'",
    "assertion.repository_id == '${var.github_repository.id}'",
  ])

  attribute_mapping = {
    "google.subject"                = "assertion.sub"
    "attribute.repository_id"       = "assertion.repository_id"
    "attribute.repository_owner_id" = "assertion.repository_owner_id"
    "attribute.ref"                 = "assertion.ref"
    # Joined so that a single principalSet can require "this repository AND
    # this branch" (used for every identity that can change something).
    "attribute.repository_ref" = "assertion.repository_id + '@' + assertion.ref"
  }

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

locals {
  pool               = google_iam_workload_identity_pool.github.name
  any_ref_principal  = "principalSet://iam.googleapis.com/${local.pool}/attribute.repository_id/${var.github_repository.id}"
  main_ref_principal = "principalSet://iam.googleapis.com/${local.pool}/attribute.repository_ref/${var.github_repository.id}@refs/heads/main"
}

# -----------------------------------------------------------------------------
# Terraform's own identities.
#   tf-plan   read-only; any branch, so pull requests get a plan.
#   tf-apply  can change the project; `main` only.
# -----------------------------------------------------------------------------
resource "google_service_account" "tf_plan" {
  account_id   = "tf-plan"
  display_name = "Terraform plan (GitHub Actions, any branch, read-only)"
}

resource "google_service_account" "tf_apply" {
  account_id   = "tf-apply"
  display_name = "Terraform apply (GitHub Actions, main only)"
}

resource "google_service_account_iam_member" "tf_plan_wif" {
  service_account_id = google_service_account.tf_plan.name
  role               = "roles/iam.workloadIdentityUser"
  member             = local.any_ref_principal
}

resource "google_service_account_iam_member" "tf_apply_wif" {
  service_account_id = google_service_account.tf_apply.name
  role               = "roles/iam.workloadIdentityUser"
  member             = local.main_ref_principal
}

# Read-only: `viewer` for resources, `securityReviewer` to read IAM policies
# (a plan must compare them), and the state objects. Plans on pull requests
# run with -lock=false, so this identity never writes to the bucket.
resource "google_project_iam_member" "tf_plan" {
  for_each = toset(["roles/viewer", "roles/iam.securityReviewer"])

  project = var.project_id
  role    = each.value
  member  = google_service_account.tf_plan.member
}

resource "google_storage_bucket_iam_member" "tf_plan_state" {
  bucket = google_storage_bucket.state.name
  role   = "roles/storage.objectViewer"
  member = google_service_account.tf_plan.member
}

# What the application stack creates, and nothing broader:
#   bigquery.dataOwner   create the prediction-log dataset and grant the log
#                        sink write access to that one dataset
#   logging.configWriter create the sink
resource "google_project_iam_member" "tf_apply" {
  for_each = toset([
    "roles/artifactregistry.admin",
    "roles/bigquery.dataOwner",
    "roles/iam.serviceAccountAdmin",
    "roles/logging.configWriter",
    "roles/run.admin",
    "roles/serviceusage.serviceUsageAdmin",
  ])

  project = var.project_id
  role    = each.value
  member  = google_service_account.tf_apply.member
}

# Managing project IAM normally means being able to grant any role, including
# Owner, to anyone, yourself included. This condition limits tf-apply to
# granting (and revoking) exactly the project-level roles the application
# stack uses. Google evaluates it on every setIamPolicy call.
resource "google_project_iam_member" "tf_apply_iam_admin" {
  project = var.project_id
  role    = "roles/resourcemanager.projectIamAdmin"
  member  = google_service_account.tf_apply.member

  condition {
    title       = "only-application-roles"
    description = "tf-apply may only grant or revoke the roles listed here."
    expression  = "api.getAttribute('iam.googleapis.com/modifiedGrantsByRole', []).hasOnly(${jsonencode(var.grantable_project_roles)})"
  }
}

resource "google_storage_bucket_iam_member" "tf_apply_state" {
  bucket = google_storage_bucket.state.name
  role   = "roles/storage.objectAdmin"
  member = google_service_account.tf_apply.member
}
