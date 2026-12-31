output "service_account_email" {
  description = "Email of the Hush onboarding service account."
  value       = google_service_account.hush.email
}

output "service_account_id" {
  description = "Full resource ID of the Hush onboarding service account."
  value       = google_service_account.hush.id
}

output "onboarded_project_ids" {
  description = "List of GCP project IDs that were onboarded."
  value       = [for k, m in module.project_onboard : m.project_id]
}

output "projects_without_billing" {
  description = <<-EOT
    Onboarded projects without a billing account, each with the APIs that were
    not enabled on it for that reason. The features that call those APIs return
    nothing for these projects.
  EOT
  value = {
    for k, m in module.project_onboard : k => m.apis_skipped_without_billing
    if length(m.apis_skipped_without_billing) > 0
  }
}
