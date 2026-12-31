resource "google_service_account" "hush" {
  account_id   = local.service_account_id
  display_name = "Hush Security"
  description  = "Integration with Hush Security (${var.hush_org_id}${var.hush_integration_id != null ? " / ${var.hush_integration_id}" : ""})"
  project      = local.service_account_project_id

  # the module's root anchor also carries cross-variable validation
  # (terraform_data would need >= 1.4; the module supports >= 1.3)
  lifecycle {
    precondition {
      condition     = !var.vertex_activity_readonly || var.vertex_agents_readonly
      error_message = "vertex_activity_readonly requires vertex_agents_readonly: agent activity joins to the agent inventory it discovers."
    }
  }
}

resource "google_service_account_iam_member" "hush_impersonation" {
  service_account_id = google_service_account.hush.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "serviceAccount:${var.hush_service_account_email}"
}

resource "google_organization_iam_member" "browser" {
  org_id = var.gcp_organization_id
  role   = "roles/browser"
  member = local.iam_member
}

resource "google_organization_iam_member" "hush_roles" {
  for_each = toset(local.organization_roles)

  org_id = var.gcp_organization_id
  role   = each.value
  member = local.iam_member
}

resource "google_project_service" "required_apis" {
  # IAM calls are billed to the service account's own project, so it needs the
  # feature APIs too, whether or not it is one of the monitored projects.
  for_each = toset(concat([
    "cloudresourcemanager.googleapis.com",
    "cloudasset.googleapis.com",
    "monitoring.googleapis.com",
    "policyanalyzer.googleapis.com",
  ], local.per_project_apis))

  project            = local.service_account_project_id
  service            = each.value
  disable_on_destroy = false
}
