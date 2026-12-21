locals {
  # projects/123/locations/global/workloadIdentityPools/github
  pool = regex("^(.+)/providers/[^/]+$", var.workload_identity_provider)[0]

  # Only workflow runs on `main` of this repository can deploy: the same rule
  # as the pipeline README, expressed against immutable IDs (bootstrap/ maps
  # attribute.repository_ref = repository_id@ref).
  deploy_principal = "principalSet://iam.googleapis.com/${local.pool}/attribute.repository_ref/${var.github_repository_id}@refs/heads/main"

  image_base = "${var.region}-docker.pkg.dev/${var.project_id}/${var.registry_id}/${var.service_name}"
}
