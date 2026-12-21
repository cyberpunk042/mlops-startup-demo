# The prediction log's sink (infra/logs.tf) writes as the project's Cloud
# Logging service agent, and the application stack grants that agent access to
# the prediction dataset. Google creates service agents when a service first
# needs one, which can be after that grant: on a new project, the first apply
# failed with "Service account service-<number>@gcp-sa-logging.iam.gserviceaccount.com
# does not exist". Google's answer is to create the agent before granting it
# anything, because "you can't grant roles to service agents that don't exist
# yet" (https://cloud.google.com/iam/docs/create-service-agents).
#
# The bootstrap does it because it runs first, as a project owner; tf-apply
# keeps its narrow permissions.
resource "google_workload_identity_service_agent" "logging" {
  parent = "projects/${data.google_project.this.number}/locations/global/serviceProducers/logging.googleapis.com"

  depends_on = [google_project_service.this]
}

# An agent created on request is not given the role Google would grant it
# automatically, so grant it here (Cloud Logging Service Agent, on the project).
resource "google_project_iam_member" "logging_agent" {
  project = var.project_id
  role    = "roles/logging.serviceAgent"
  member  = "serviceAccount:service-${data.google_project.this.number}@gcp-sa-logging.iam.gserviceaccount.com"

  depends_on = [google_workload_identity_service_agent.logging]
}
