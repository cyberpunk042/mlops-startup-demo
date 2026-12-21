variable "deployer_account_id" {
  description = "Service account the delivery pipeline deploys with (GCP_DEPLOY_SA)."
  type        = string
  default     = "gha-deployer"
}

variable "github_repository_id" {
  description = "Numeric ID of the GitHub repository whose `main` branch may deploy (same value as in bootstrap/)."
  type        = number
}

variable "max_instances" {
  description = "Upper bound on Cloud Run instances: a cost ceiling as much as a capacity setting."
  type        = number
  default     = 10

  validation {
    condition     = var.max_instances >= 1 && var.max_instances <= 100
    error_message = "max_instances must be between 1 and 100."
  }
}

variable "project_id" {
  description = "Google Cloud project, as in bootstrap/."
  type        = string
}

variable "public" {
  description = "Allow unauthenticated requests. The pipeline's smoke test calls the candidate revision without credentials (pipeline README §3.4), so false also needs a token in that test."
  type        = bool
  default     = true
}

variable "region" {
  description = "Region of the registry and the service."
  type        = string
  default     = "northamerica-northeast1"
}

variable "registry_id" {
  description = "Artifact Registry repository for the serving images (GAR_REPOSITORY). Each image carries its model."
  type        = string
  default     = "models"
}

variable "prediction_dataset_id" {
  description = "BigQuery dataset that receives the service's prediction log."
  type        = string
  default     = "churn_predictions"

  validation {
    condition     = can(regex("^[A-Za-z0-9_]+$", var.prediction_dataset_id)) && length(var.prediction_dataset_id) <= 1024
    error_message = "BigQuery dataset IDs contain only letters, digits and underscores."
  }
}

variable "prediction_retention_days" {
  description = "Days a day's predictions are kept. The table is partitioned by day, so whole days expire together. The default covers a quarter of history for comparing what the model saw with what it was trained on."
  type        = number
  default     = 90

  validation {
    condition     = var.prediction_retention_days >= 1 && var.prediction_retention_days <= 3650
    error_message = "prediction_retention_days must be between 1 and 3650."
  }
}

variable "runtime_account_id" {
  description = "Service account the service runs as (CLOUD_RUN_RUNTIME_SA). It has no roles: it reads only the model baked into its image."
  type        = string
  default     = "churn-runtime"
}

variable "service_name" {
  description = "Cloud Run service name (CLOUD_RUN_SERVICE); also the image name in the registry."
  type        = string
  default     = "churn"
}

variable "terraform_service_account" {
  description = "Email of tf-apply from bootstrap/; it needs to act as the runtime identity to create the service."
  type        = string
}

variable "untagged_image_retention_days" {
  description = "Untagged images (left behind by re-pushed tags) are deleted after this many days."
  type        = number
  default     = 14
}

variable "workload_identity_provider" {
  description = "GCP_WIF_PROVIDER output of bootstrap/: projects/<number>/locations/global/workloadIdentityPools/github/providers/github."
  type        = string

  validation {
    condition     = can(regex("^projects/[0-9]+/locations/global/workloadIdentityPools/[^/]+/providers/[^/]+$", var.workload_identity_provider))
    error_message = "Use the provider's full resource name, starting with projects/<project number>/."
  }
}
