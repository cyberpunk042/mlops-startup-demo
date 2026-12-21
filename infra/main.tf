# -----------------------------------------------------------------------------
# The Cloud Run service. Terraform owns its shape (identity, scaling,
# resources, ingress); the pipeline owns what runs in it (image and traffic).
# The first revision is Google's public "hello" image: the pipeline's
# `no_traffic` deploy needs an existing service (pipeline README §6).
# -----------------------------------------------------------------------------
resource "google_cloud_run_v2_service" "app" {
  name     = var.service_name
  location = var.region
  ingress  = "INGRESS_TRAFFIC_ALL"

  # Deleting the service deletes its URL and revision history.
  deletion_protection = true

  template {
    service_account                  = google_service_account.runtime.email
    max_instance_request_concurrency = 80
    timeout                          = "30s"

    scaling {
      min_instance_count = 0
      max_instance_count = var.max_instances
    }

    containers {
      image = "us-docker.pkg.dev/cloudrun/container/hello"

      resources {
        limits = {
          cpu = "1"
          # The pipeline deploys with --memory=1Gi (pipeline README §3.4): the
          # same value here, so an apply never shrinks a revision.
          memory = "1Gi"
        }
        cpu_idle          = true # billed only while handling requests
        startup_cpu_boost = true
      }
    }
  }

  lifecycle {
    # Written by every deployment of the pipeline. Without this, each
    # `terraform apply` would roll the service back to the hello image.
    ignore_changes = [
      client,
      client_version,
      template[0].containers[0].image,
      template[0].labels,
      template[0].revision,
      traffic,
    ]
  }

  depends_on = [google_service_account_iam_member.terraform_acts_as_runtime]
}

# A public prediction API: anyone may invoke it, and the pipeline's smoke test
# calls the candidate revision without credentials. Set var.public = false for
# an internal model, and give the smoke test an ID token.
resource "google_cloud_run_v2_service_iam_member" "public" {
  count = var.public ? 1 : 0

  name     = google_cloud_run_v2_service.app.name
  location = google_cloud_run_v2_service.app.location
  role     = "roles/run.invoker"
  member   = "allUsers"
}
