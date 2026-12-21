variable "github_repository" {
  description = <<-EOT
    The GitHub repository allowed to run Terraform and deploy. The numeric IDs
    are what the trust condition checks: names can be freed and re-registered
    by someone else, IDs cannot. Read them with:
      gh api repos/OWNER/REPO --jq '{id: .id, owner_id: .owner.id}'
  EOT
  type = object({
    owner    = string
    name     = string
    owner_id = number
    id       = number
  })

  validation {
    condition     = var.github_repository.owner_id > 0 && var.github_repository.id > 0
    error_message = "owner_id and id must be the numeric GitHub IDs, not names."
  }
}

variable "project_id" {
  description = "Google Cloud project that hosts the model service."
  type        = string
}

variable "region" {
  description = "Default region; also the location of the state bucket."
  type        = string
  default     = "northamerica-northeast1"
}

variable "state_bucket" {
  description = "Name of the Terraform state bucket created in README §6.1 (globally unique)."
  type        = string
}

variable "grantable_project_roles" {
  description = "The only project-level roles tf-apply may grant. Must cover every google_project_iam_member in the application stack."
  type        = list(string)
  default     = ["roles/run.developer"]
}
