# Unit tests: `terraform test` from bootstrap/. A mock provider stands in for
# Google Cloud, so no account or credentials are needed; computed values
# (emails, numbers) are generated, the rest comes from the configuration.
mock_provider "google" {
  mock_data "google_project" {
    defaults = {
      number = "123456789012"
    }
  }

  # Generated strings are not valid IAM members; give service accounts a
  # well-formed identity (all mocked accounts share it, which is enough here).
  mock_resource "google_service_account" {
    defaults = {
      email  = "mock@acme-web.iam.gserviceaccount.com"
      member = "serviceAccount:mock@acme-web.iam.gserviceaccount.com"
      name   = "projects/acme-web/serviceAccounts/mock@acme-web.iam.gserviceaccount.com"
    }
  }

  mock_resource "google_iam_workload_identity_pool" {
    defaults = {
      name = "projects/123456789012/locations/global/workloadIdentityPools/github"
    }
  }
}

# The state bucket is adopted with an import block, and mock providers cannot
# import. Overriding the resource lets the test go through the import while
# keeping every configured argument for the assertions below.
override_resource {
  target = google_storage_bucket.state
}

variables {
  project_id   = "acme-web"
  state_bucket = "acme-web-tfstate"
  github_repository = {
    owner    = "acme"
    name     = "web"
    owner_id = 1111
    id       = 2222
  }
}

run "trust_is_bound_to_repository_ids" {
  assert {
    condition     = google_iam_workload_identity_pool_provider.github.attribute_condition == "assertion.repository_owner_id == '1111' && assertion.repository_id == '2222'"
    error_message = "The provider must only accept tokens for this owner ID and repository ID."
  }

  assert {
    condition     = google_iam_workload_identity_pool_provider.github.oidc[0].issuer_uri == "https://token.actions.githubusercontent.com"
    error_message = "Only GitHub Actions tokens are accepted."
  }

  assert {
    condition     = google_iam_workload_identity_pool_provider.github.attribute_mapping["attribute.repository_ref"] == "assertion.repository_id + '@' + assertion.ref"
    error_message = "The repository_ref attribute must join the repository ID and the ref."
  }
}

run "apply_identity_is_main_only" {
  assert {
    condition     = endswith(google_service_account_iam_member.tf_apply_wif.member, "/attribute.repository_ref/2222@refs/heads/main")
    error_message = "tf-apply must be impersonable from refs/heads/main of the repository only."
  }

  assert {
    condition     = endswith(google_service_account_iam_member.tf_plan_wif.member, "/attribute.repository_id/2222")
    error_message = "tf-plan must be impersonable from the repository (any ref) only."
  }
}

run "plan_identity_is_read_only" {
  assert {
    condition     = toset(keys(google_project_iam_member.tf_plan)) == toset(["roles/viewer", "roles/iam.securityReviewer"])
    error_message = "tf-plan must only hold read-only project roles."
  }

  assert {
    condition     = google_storage_bucket_iam_member.tf_plan_state.role == "roles/storage.objectViewer"
    error_message = "tf-plan must only read the state."
  }
}

run "apply_identity_cannot_grant_arbitrary_roles" {
  assert {
    condition     = google_project_iam_member.tf_apply_iam_admin.condition[0].expression == "api.getAttribute('iam.googleapis.com/modifiedGrantsByRole', []).hasOnly([\"roles/run.developer\"])"
    error_message = "projectIamAdmin must be conditioned on the list of grantable roles."
  }

  assert {
    condition     = !contains(keys(google_project_iam_member.tf_apply), "roles/owner") && !contains(keys(google_project_iam_member.tf_apply), "roles/editor")
    error_message = "tf-apply must not hold basic roles."
  }
}

run "state_bucket_is_protected" {
  assert {
    condition     = google_storage_bucket.state.versioning[0].enabled
    error_message = "State must be versioned so a bad write can be rolled back."
  }

  assert {
    condition     = google_storage_bucket.state.public_access_prevention == "enforced" && google_storage_bucket.state.uniform_bucket_level_access
    error_message = "The state bucket must never be public and must use uniform access."
  }

  assert {
    condition     = google_storage_bucket.state.deletion_policy == "PREVENT"
    error_message = "The state bucket must be protected from deletion."
  }
}

run "storage_access_is_audited" {
  assert {
    condition = google_project_iam_audit_config.storage.project == "acme-web" && google_project_iam_audit_config.storage.service == "storage.googleapis.com" && toset([
      for c in google_project_iam_audit_config.storage.audit_log_config : c.log_type
    ]) == toset(["ADMIN_READ", "DATA_READ", "DATA_WRITE"])
    error_message = "Every read and write of the state is recorded (Cloud Audit Logs, Data Access), in place of a usage-log bucket."
  }
}

run "rejects_names_in_place_of_ids" {
  command = plan

  variables {
    github_repository = {
      owner    = "acme"
      name     = "web"
      owner_id = 0
      id       = 0
    }
  }

  expect_failures = [var.github_repository]
}

run "apply_identity_has_exactly_the_stack_roles" {
  command = plan

  assert {
    condition = toset(keys(google_project_iam_member.tf_apply)) == toset([
      "roles/artifactregistry.admin",
      "roles/bigquery.dataOwner",
      "roles/iam.serviceAccountAdmin",
      "roles/logging.configWriter",
      "roles/run.admin",
      "roles/serviceusage.serviceUsageAdmin",
    ])
    error_message = "tf-apply holds exactly what infra/ creates: registry, prediction dataset and sink, service accounts, Cloud Run, APIs."
  }

  assert {
    condition     = contains(keys(google_project_service.this), "bigquery.googleapis.com") && contains(keys(google_project_service.this), "logging.googleapis.com")
    error_message = "The prediction log needs the BigQuery and Logging APIs."
  }
}

# The application stack grants the Cloud Logging service agent access to the
# prediction dataset. On a new project that agent does not exist until a
# service needs it, so the bootstrap creates it first, and gives it the role
# Google would have granted.
run "logging_agent_exists_before_the_stack_grants_it" {
  command = plan

  assert {
    condition     = google_workload_identity_service_agent.logging.parent == "projects/123456789012/locations/global/serviceProducers/logging.googleapis.com"
    error_message = "The bootstrap must create the project's Cloud Logging service agent."
  }
  assert {
    condition     = contains(local.services, "workloadidentity.googleapis.com")
    error_message = "Creating service agents needs the Workload Identity API."
  }
  assert {
    condition = (
      google_project_iam_member.logging_agent.role == "roles/logging.serviceAgent" &&
      google_project_iam_member.logging_agent.member == "serviceAccount:service-123456789012@gcp-sa-logging.iam.gserviceaccount.com"
    )
    error_message = "The created agent must get the role Google grants it automatically."
  }
}
