output "github_variables" {
  description = "Repository variables the Terraform workflow reads (README §6.3). Identifiers, not secrets."
  value = {
    GCP_PROJECT_ID     = var.project_id
    GCP_REGION         = var.region
    GCP_WIF_PROVIDER   = google_iam_workload_identity_pool_provider.github.name
    TF_PLAN_SA         = google_service_account.tf_plan.email
    TF_APPLY_SA        = google_service_account.tf_apply.email
    TF_STATE_BUCKET    = google_storage_bucket.state.name
    GCP_PROJECT_NUMBER = data.google_project.this.number
  }
}

output "workload_identity_pool" {
  description = "Full resource name of the pool; input `workload_identity_pool` of the application stack."
  value       = google_iam_workload_identity_pool.github.name
}
