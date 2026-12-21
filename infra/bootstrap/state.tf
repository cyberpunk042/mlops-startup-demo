# The bucket that holds every state file of this repository. It is created by
# hand once (README §6.1) because Terraform needs it before it can run; this
# import block adopts it on the first apply, after which Terraform enforces
# the settings below like any other resource.
import {
  to = google_storage_bucket.state
  id = "${var.project_id}/${var.state_bucket}"
}

# Accepted: Google-managed encryption (AES-256 at rest) rather than a
# customer-managed key. At this size CMEK adds key operations, and a deleted
# or disabled key makes the state unreadable; the Enterprise tiers use CMEK.
#
# Access to the state is recorded by Cloud Audit Logs (Data Access), which
# audit.tf enables for the project; no usage-log bucket.
#trivy:ignore:GCP-0066
resource "google_storage_bucket" "state" {
  name     = var.state_bucket
  location = var.region

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  # Losing this bucket loses track of every resource; Terraform refuses to
  # delete it and so does Google (PREVENT).
  deletion_policy = "PREVENT"

  # Every state write is a new object generation: a bad apply can be rolled
  # back by restoring the previous generation.
  versioning {
    enabled = true
  }

  lifecycle_rule {
    condition {
      num_newer_versions = 50
      with_state         = "ARCHIVED"
    }
    action {
      type = "Delete"
    }
  }

  depends_on = [google_project_service.this]

  lifecycle {
    prevent_destroy = true
  }
}
