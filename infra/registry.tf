resource "google_artifact_registry_repository" "apps" {
  repository_id = var.registry_id
  location      = var.region
  format        = "DOCKER"
  description   = "Images built by the delivery pipeline, one per commit on main."

  # The pipeline tags each image with its commit SHA and deploys by digest:
  # a tag never needs to move, so moving one is refused.
  docker_config {
    immutable_tags = true
  }

  # Keep the recent history for rollbacks; delete the rest. KEEP wins over
  # DELETE when both match.
  cleanup_policies {
    id     = "keep-recent"
    action = "KEEP"
    most_recent_versions {
      keep_count = 30
    }
  }

  cleanup_policies {
    id     = "delete-untagged"
    action = "DELETE"
    condition {
      tag_state  = "UNTAGGED"
      older_than = "${var.untagged_image_retention_days * 86400}s"
    }
  }

  cleanup_policies {
    id     = "delete-old"
    action = "DELETE"
    condition {
      tag_state  = "ANY"
      older_than = "${90 * 86400}s"
    }
  }
}
