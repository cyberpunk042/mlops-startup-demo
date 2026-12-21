# -----------------------------------------------------------------------------
# Who read or wrote which object, in every bucket of the project: Cloud Audit
# Logs, Data Access, for Cloud Storage. Google recommends these over per-bucket
# usage logs, which are delivered hourly with no guarantee of completeness and
# mainly serve buckets open to allUsers (none here: public access prevention).
# Admin Activity logs (bucket and IAM changes) are always on and cannot be
# disabled.
#
# Here, not in infra/: it changes the project's IAM policy, which only the
# administrator applying this root may do. It is authoritative for the
# storage service's audit configuration in this project.
#
# Cost: Data Access logs are billed by volume beyond Cloud Logging's free
# allotment. Here that is mostly the pipeline's state reads and writes.
# -----------------------------------------------------------------------------
resource "google_project_iam_audit_config" "storage" {
  project = var.project_id
  service = "storage.googleapis.com"

  # Reads of configuration and metadata, such as a bucket's IAM policy.
  audit_log_config {
    log_type = "ADMIN_READ"
  }

  # Object reads and writes.
  audit_log_config {
    log_type = "DATA_READ"
  }

  audit_log_config {
    log_type = "DATA_WRITE"
  }
}
