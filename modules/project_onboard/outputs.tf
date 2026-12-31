output "project_id" {
  description = "The GCP project ID that was onboarded."
  value       = var.project_id
}

output "apis_skipped_without_billing" {
  description = "APIs not enabled on this project because it has no billing account."
  value       = local.apis_skipped_without_billing
}
