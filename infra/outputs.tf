output "github_variables" {
  description = "The delivery pipeline's repository variables (pipeline README §6.2), with these exact names."
  value = {
    CLOUD_RUN_RUNTIME_SA = google_service_account.runtime.email
    CLOUD_RUN_SERVICE    = google_cloud_run_v2_service.app.name
    GAR_REPOSITORY       = google_artifact_registry_repository.apps.repository_id
    GCP_DEPLOY_SA        = google_service_account.deployer.email
    GCP_PROJECT_ID       = var.project_id
    GCP_REGION           = var.region
    GCP_WIF_PROVIDER     = var.workload_identity_provider
  }
}

output "image" {
  description = "Image path the pipeline pushes to (without tag or digest)."
  value       = local.image_base
}

output "prediction_table" {
  description = "Where the prediction log lands: Cloud Logging names the table after the log (run.googleapis.com/stdout)."
  value       = "${var.project_id}.${google_bigquery_dataset.predictions.dataset_id}.run_googleapis_com_stdout"
}

output "service_url" {
  description = "HTTPS URL of the service."
  value       = google_cloud_run_v2_service.app.uri
}
