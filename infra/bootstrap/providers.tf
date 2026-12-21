# Applied once, from a workstation, by a project owner using Application
# Default Credentials (`gcloud auth application-default login`).
provider "google" {
  project = var.project_id
  region  = var.region

  default_labels = {
    managed-by = "terraform"
    stack      = "bootstrap"
  }
}
