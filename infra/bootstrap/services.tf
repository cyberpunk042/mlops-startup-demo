# APIs the bootstrap and the application stack need. Disabling an API on
# destroy would break anything else in the project that uses it, so removing
# one from this list only stops managing it ("ABANDON").
locals {
  services = toset([
    "artifactregistry.googleapis.com",
    "bigquery.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "logging.googleapis.com",
    "run.googleapis.com",
    "serviceusage.googleapis.com",
    "storage.googleapis.com",
    "sts.googleapis.com",
    "workloadidentity.googleapis.com",
  ])
}

resource "google_project_service" "this" {
  for_each = local.services

  service         = each.value
  deletion_policy = "ABANDON"
}
