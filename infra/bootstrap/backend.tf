# Partial configuration: the bucket name is supplied at init time, so the same
# code works for any project:
#
#   terraform init -backend-config="bucket=<state bucket>"
#
# The bucket itself is created once with gcloud (README §6.1) and adopted by
# this configuration on the first apply (see the import block in state.tf).
terraform {
  backend "gcs" {
    prefix = "bootstrap"
  }
}
