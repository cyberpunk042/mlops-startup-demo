# Same bucket as bootstrap/, another prefix. The bucket name comes from the
# TF_STATE_BUCKET repository variable:
#
#   terraform init -backend-config="bucket=$TF_STATE_BUCKET"
#
# GCS locks natively (a .tflock object next to the state).
terraform {
  backend "gcs" {
    prefix = "app"
  }
}
