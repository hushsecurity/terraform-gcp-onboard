variable "hush_org_id" {
  description = "Your Hush Security organization ID."
  type        = string

  validation {
    condition     = can(regex("^org-[a-zA-Z0-9]+$", var.hush_org_id)) && length(var.hush_org_id) >= 8 && length(var.hush_org_id) <= 30
    error_message = "hush_org_id must be a valid Hush organization ID (e.g., org-us1234567890abc)."
  }
}

variable "hush_integration_id" {
  description = <<-EOT
    Your Hush Security integration ID. When null, a unique service account name
    is generated automatically.
  EOT
  type        = string
  default     = null

  validation {
    condition     = var.hush_integration_id == null || (can(regex("^int-[a-zA-Z0-9]+$", var.hush_integration_id)) && length(var.hush_integration_id) >= 8 && length(var.hush_integration_id) <= 30)
    error_message = "hush_integration_id must be a valid Hush integration ID (e.g., int-euKJQV2sHmnOUSFPRw)."
  }
}

variable "gcp_organization_id" {
  description = <<-EOT
    Numeric GCP organization ID. Scopes project discovery and grants org-level
    roles/browser.
  EOT
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.gcp_organization_id))
    error_message = "gcp_organization_id must be a numeric GCP organization ID."
  }
}

variable "onboarding_scope" {
  description = <<-EOT
    Where the feature roles are granted. "organization" grants them once on the
    organization, so every project in it is covered, new ones included.
    "project" grants them on each onboarded project. APIs and Vertex activity
    logging are set up per onboarded project in both.
  EOT
  type        = string
  default     = "organization"

  validation {
    condition     = contains(["organization", "project"], var.onboarding_scope)
    error_message = "onboarding_scope must be \"organization\" or \"project\"."
  }
}

variable "service_account_project_id" {
  description = "GCP project ID where the service account will be created."
  type        = string
}

variable "project_ids" {
  description = <<-EOT
    Explicit list of GCP project IDs to onboard. When null, auto-discovers all
    ACTIVE projects in the organization.
  EOT
  type        = list(string)
  default     = null
}

variable "excluded_project_ids" {
  description = <<-EOT
    Project IDs to exclude from auto-discovery. Ignored when project_ids is
    provided.
  EOT
  type        = list(string)
  default     = []
}

variable "iam_readonly" {
  description = "Enable IAM read-only access for security review and audit logs."
  type        = bool
  default     = true
}

variable "secret_manager_readonly" {
  description = "Enable Secret Manager read-only access."
  type        = bool
  default     = true
}

variable "gcs_tf_state_readonly" {
  description = "Enable GCS read-only access for Terraform state file scanning."
  type        = bool
  default     = true
}

variable "vertex_agents_readonly" {
  description = <<-EOT
    Enable Vertex AI read-only access for AI-agent discovery. Self-contained —
    also grants the IAM/logging/policy-analyzer read roles and APIs it needs, so
    it works independently of iam_readonly / enable_per_project_apis. Free: read
    roles only.
  EOT
  type        = bool
  default     = true
}

variable "vertex_activity_readonly" {
  description = <<-EOT
    Enable read access to Vertex AI agent-activity audit logs: creates a log
    view scoped to aiplatform Data Access entries and grants
    roles/logging.viewAccessor on that view only (no project-wide private-log
    read), and — with manage_vertex_audit_config — turns on Data Access audit
    logs for aiplatform.googleapis.com on monitored projects. Off by default:
    audit-log ingestion is billable. Requires vertex_agents_readonly, which
    discovers the agents the activity joins to.
  EOT
  type        = bool
  default     = false
}

variable "manage_vertex_audit_config" {
  description = <<-EOT
    With vertex_activity_readonly, manage the aiplatform.googleapis.com audit
    config (DATA_READ) on monitored projects. Set to false to take the read
    grant without the module mutating audit configs (e.g. when Data Access
    logging is already enforced by org policy). NOTE: the audit config is
    authoritative for the aiplatform service — it replaces any pre-existing
    aiplatform audit config (other services are untouched), and disabling the
    toggle or destroying removes it entirely.
  EOT
  type        = bool
  default     = true
}

variable "exclude_non_agent_vertex_logs" {
  description = <<-EOT
    With vertex_activity_readonly, add a _Default-sink exclusion dropping the
    aiplatform Data Access entries Hush does not read, so they are not billed.
    MUST be false for anyone already collecting aiplatform Data Access logs
    (own audit config or org-wide allServices) — excluded entries are never
    stored and cannot be recovered.
  EOT
  type        = bool
  default     = true
}

variable "mcp_registry_readonly" {
  description = <<-EOT
    Enable API Hub read-only access for MCP-registry discovery. Self-contained —
    also grants the IAM/logging/policy-analyzer read roles and APIs it needs, so
    it works independently of iam_readonly / enable_per_project_apis.
  EOT
  type        = bool
  default     = true
}

variable "entitlements_readonly" {
  description = <<-EOT
    Enable IAM entitlement scanning. Grants roles/iam.roleViewer to read custom
    role definitions; bindings are read through roles/cloudasset.viewer, which
    is always granted. With onboarding_scope "organization" it also grants
    roles/iam.securityReviewer there, and roles/iam.organizationRoleViewer in
    place of roleViewer, so the policies of the organization and its folders and
    the organization's custom roles are read too. With "project" those are not
    granted and what a principal inherits from above is not seen.
  EOT
  type        = bool
  default     = true
}

variable "certificates_readonly" {
  description = <<-EOT
    Enable certificate scanning: Compute Engine SSL certificates, and Certificate
    Manager certificates and trust configs. Grants roles/iam.securityReviewer,
    the same role iam_readonly grants, so it works with iam_readonly off. No API
    is enabled: a project that has not enabled compute or certificatemanager has
    no certificates to read.
  EOT
  type        = bool
  default     = true
}

variable "enable_per_project_apis" {
  description = <<-EOT
    Enable the APIs the enabled features call on each monitored project and on
    the service-account project. APIs are never disabled, not on destroy either.
    If apply fails with "Permission denied to list services" on some projects,
    set this to false, re-apply, and enable the APIs on those projects yourself.
  EOT
  type        = bool
  default     = true
}

variable "artifact_registry_readonly" {
  description = <<-EOT
    Enable Artifact Registry read-only access for container image scanning.
  EOT
  type        = bool
  default     = true
}

variable "hush_service_account_email" {
  description = <<-EOT
    Email of the Hush Security service account that will impersonate the
    onboarding SA.
  EOT
  type        = string
  default     = "hushsecurity@hush-security-integration.iam.gserviceaccount.com"

  validation {
    condition     = can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", var.hush_service_account_email))
    error_message = "hush_service_account_email must be a valid email address."
  }
}
