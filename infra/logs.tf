# -----------------------------------------------------------------------------
# The prediction log. The service prints one JSON line per prediction
# (pipeline src/churn/serve.py): event, model version, features, probability.
# Cloud Run turns each line into a log entry with that jsonPayload, and this
# sink routes the entries to BigQuery, from the first day the model serves.
#
# Why from day one: the question "what did the model see, and what did it
# answer?" comes up with the first complaint or the first drop in a business
# metric, and only data collected before that moment can answer it. It is
# also what the Scale-up and Enterprise tiers compare training data with.
# -----------------------------------------------------------------------------

# Google-managed encryption rather than a customer-managed key, for the same
# reason as the state bucket (bootstrap/state.tf). The data is the request
# features and a probability, with no customer identifier.
resource "google_bigquery_dataset" "predictions" {
  dataset_id    = var.prediction_dataset_id
  friendly_name = "${var.service_name} predictions"
  description   = "Prediction log of the ${var.service_name} Cloud Run service, routed by the ${local.sink_name} log sink. Partitioned by day; partitions expire after ${var.prediction_retention_days} days."
  location      = var.region

  # Retention is a property of the data, enforced by BigQuery: every daily
  # partition is dropped once it is older than this.
  default_partition_expiration_ms = var.prediction_retention_days * 86400000

  # Deleting the dataset would delete the history it exists to keep.
  delete_contents_on_destroy = false

  lifecycle {
    prevent_destroy = true
  }
}

locals {
  sink_name = "${var.service_name}-predictions"
}

resource "google_logging_project_sink" "predictions" {
  name        = local.sink_name
  description = "Prediction log lines of the ${var.service_name} service to BigQuery."
  destination = "bigquery.googleapis.com/projects/${var.project_id}/datasets/${google_bigquery_dataset.predictions.dataset_id}"

  # Only the prediction lines of this service. BigQuery fixes a table's
  # schema from the first entry it receives: anything else in the same log
  # (start-up messages, request logs) would either set the wrong schema or be
  # rejected as a mismatch.
  filter = join(" AND ", [
    "resource.type=\"cloud_run_revision\"",
    "resource.labels.service_name=\"${var.service_name}\"",
    "logName=\"projects/${var.project_id}/logs/run.googleapis.com%2Fstdout\"",
    "jsonPayload.event=\"prediction\"",
  ])

  # One table per log, partitioned by the entry's timestamp, instead of one
  # table per day: queries filter on the partition and read only those days.
  bigquery_options {
    use_partitioned_tables = true
  }

  # A service account of the sink's own, granted on this dataset only.
  unique_writer_identity = true
}

resource "google_bigquery_dataset_iam_member" "sink_writer" {
  dataset_id = google_bigquery_dataset.predictions.dataset_id
  role       = "roles/bigquery.dataEditor"
  member     = google_logging_project_sink.predictions.writer_identity
}
