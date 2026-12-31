# Hush Security GCP Onboarding Terraform Module

Terraform module to integrate your GCP project(s) with Hush Security.

## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.3.0 |
| google | >= 4.0 |
| random | >= 3.0 |

## Onboarding scope

`onboarding_scope` chooses where the read roles of the enabled features are granted.

- **`organization`** (default, recommended): the roles are bound once on the organization, so every project in it is covered, including projects created later. The apply is short regardless of the number of projects.
- **`project`**: the roles are bound on each onboarded project and nothing but `roles/browser` is granted on the organization. A project created later has no roles until the next apply.

In both scopes the APIs, and Vertex activity logging when enabled, are set up per onboarded project. `project_ids` and `excluded_project_ids` choose those projects:

| | `organization` scope | `project` scope |
|---|---|---|
| Roles | on the organization | on each onboarded project |
| APIs and Vertex activity logging | on each onboarded project | on each onboarded project |
| A project left out with `excluded_project_ids` | readable through the organization roles, no API enabled on it, not scanned unless selected in Hush | no access |

Which projects Hush scans is chosen in the Hush integration, in either scope.

## Project selection

- **Explicit**: list the projects in `project_ids`.
- **Auto-discovery**: with `project_ids` unset, all active projects under the organization are onboarded, including folders up to three levels deep. For deeper nesting, set `project_ids` explicitly.

## Upgrading from 1.x

2.0 changes the default: without `onboarding_scope`, the roles move to the organization.

- **Keep per-project grants**: set `onboarding_scope = "project"`. The plan shows no change to the grants.
- **Move to the organization**: leave the default. One apply creates the organization bindings and destroys the per-project ones. The service account and its email do not change, so nothing has to be updated in Hush. To avoid any gap in access, first add the organization bindings alone with `terraform apply -target='module.hush_security.google_organization_iam_member.hush_roles'`, then apply the rest.

Whoever applies in organization scope needs permission to set IAM policy on the organization (for example Organization Administrator), which 1.x already needed for `roles/browser`.

## Usage

### Single Project (Explicit)

Roles on that project only.

```hcl
module "hush_security" {
  source = "hushsecurity/onboard/gcp"

  hush_org_id         = "org-us1234567890abc"
  hush_integration_id = "int-euKJQV2sHmnOUSFPRw"
  gcp_organization_id = "123456789012"

  service_account_project_id = "my-project-id"
  project_ids                = ["my-project-id"]
  onboarding_scope           = "project"
}
```

### Single Project with Hush Provider

Using the Hush Terraform provider to create the integration and onboard module together in a single apply.

```hcl
resource "hush_gcp_integration" "main" {
  name                  = "production-gcp"
  service_account_email = module.hush_security.service_account_email
}

module "hush_security" {
  source = "hushsecurity/onboard/gcp"

  hush_org_id         = "org-us1234567890abc"
  gcp_organization_id = "123456789012"

  service_account_project_id = "my-project-id"
  project_ids                = ["my-project-id"]
  onboarding_scope           = "project"
}
```

### Organization (Auto-Discover)

Roles on the organization, APIs on every active project.

```hcl
module "hush_security" {
  source = "hushsecurity/onboard/gcp"

  hush_org_id         = "org-us1234567890abc"
  hush_integration_id = "int-euKJQV2sHmnOUSFPRw"
  gcp_organization_id = "123456789012"

  service_account_project_id = "my-admin-project"

  # project_ids is null by default — discovers all active projects in the org
}
```

### Organization with Exclusions

```hcl
module "hush_security" {
  source = "hushsecurity/onboard/gcp"

  hush_org_id         = "org-us1234567890abc"
  hush_integration_id = "int-euKJQV2sHmnOUSFPRw"
  gcp_organization_id = "123456789012"

  service_account_project_id = "my-admin-project"
  excluded_project_ids       = ["sandbox-project", "temp-project"]
}
```

### Customized — Disable Features

```hcl
module "hush_security" {
  source = "hushsecurity/onboard/gcp"

  hush_org_id         = "org-us1234567890abc"
  hush_integration_id = "int-euKJQV2sHmnOUSFPRw"
  gcp_organization_id = "123456789012"

  service_account_project_id = "my-project-id"
  project_ids                = ["my-project-id"]

  # Disable features you don't need
  secret_manager_readonly     = false
  artifact_registry_readonly  = false
}
```

## Inputs

### Required Variables

| Name | Description | Type | Required |
|------|-------------|------|:--------:|
| hush_org_id | Your Hush Security organization ID. | `string` | yes |
| service_account_project_id | GCP project ID where the service account will be created. | `string` | yes |
| gcp_organization_id | Numeric GCP organization ID. Scopes discovery, receives `roles/browser`, and in `organization` scope the feature roles. | `string` | yes |

### Scope

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| onboarding_scope | Where the feature roles are granted: `organization` or `project`. | `string` | `"organization"` | no |

### Optional — Integration ID

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| hush_integration_id | Hush Security integration ID. When null, a unique service account name is generated automatically. | `string` | `null` | no |

### Project Selection

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| project_ids | Explicit list of project IDs to onboard. Null = auto-discover. | `list(string)` | `null` | no |
| excluded_project_ids | Projects to exclude from auto-discovery. | `list(string)` | `[]` | no |

### Feature Toggles

| Name | Description | IAM Roles | Type | Default |
|------|-------------|-----------|------|--------|
| iam_readonly | Enable IAM read-only access for security review and audit logs. | `roles/iam.securityReviewer`, `roles/iam.roleViewer`, `roles/logging.viewer` | `bool` | `true` |
| secret_manager_readonly | Enable Secret Manager read-only access. | `roles/secretmanager.viewer`, `roles/secretmanager.secretAccessor` | `bool` | `true` |
| gcs_tf_state_readonly | Enable GCS read-only access for Terraform state file scanning. | `roles/storage.objectViewer` | `bool` | `true` |
| artifact_registry_readonly | Enable Artifact Registry read-only access for container image scanning. | `roles/artifactregistry.reader` | `bool` | `true` |
| vertex_agents_readonly | Enable Vertex AI read-only access for AI-agent discovery. Self-contained — also grants the IAM/logging/policy-analyzer read roles and APIs it needs, so it works independently of `iam_readonly` / `enable_per_project_apis`. | `roles/aiplatform.viewer`, `roles/serviceusage.serviceUsageConsumer`, `roles/iam.securityReviewer`, `roles/logging.viewer`, `roles/policyanalyzer.activityAnalysisViewer` | `bool` | `true` |
| vertex_activity_readonly | Enable read access to Vertex AI agent-activity audit logs. Creates a log view scoped to aiplatform Data Access entries and grants access to **that view only** — no project-wide private-log read. With `manage_vertex_audit_config`, also turns on Data Access audit logs for `aiplatform.googleapis.com` plus a `_Default`-sink exclusion that drops the non-agent aiplatform entries before they are billed. **Off by default — audit-log ingestion is billable.** Requires `vertex_agents_readonly`. | `roles/logging.viewAccessor` (on the `hush-vertex-activity` view) | `bool` | `false` |
| manage_vertex_audit_config | Let the module manage the aiplatform audit config for `vertex_activity_readonly`. **The audit config is authoritative for the aiplatform service**: it replaces any pre-existing aiplatform audit config (other services untouched) and is removed on disable/destroy. Set to `false` to take only the read grant, e.g. when Data Access logging is enforced by org policy. | — | `bool` | `true` |
| exclude_non_agent_vertex_logs | Add a `_Default`-sink exclusion dropping the aiplatform Data Access entries Hush does not read, so they are not billed. **Set to `false` if you already collect aiplatform Data Access logs** (your own audit config or org-wide `allServices`) — excluded entries are never stored and cannot be recovered. | — | `bool` | `true` |
| mcp_registry_readonly | Enable API Hub read-only access for MCP-registry discovery. Self-contained (same read roles/APIs as above). | `roles/apihub.viewer`, `roles/serviceusage.serviceUsageConsumer`, `roles/iam.securityReviewer`, `roles/logging.viewer`, `roles/policyanalyzer.activityAnalysisViewer` | `bool` | `true` |
| entitlements_readonly | Enable IAM entitlement scanning. Custom role definitions need `roles/iam.roleViewer`; bindings are read through the always-granted `roles/cloudasset.viewer`. In `organization` scope it also reads the policies of the organization and its folders and the organization's custom roles; in `project` scope what a principal inherits from above its project is not seen. | `roles/iam.roleViewer`; in `organization` scope `roles/iam.organizationRoleViewer` in its place and `roles/iam.securityReviewer`, both on the organization | `bool` | `true` |
| certificates_readonly | Enable certificate scanning: Compute Engine SSL certificates, and Certificate Manager certificates and trust configs. Shares its role with `iam_readonly` and works with it off. Enables no API. | `roles/iam.securityReviewer` | `bool` | `true` |

> The two vertex-activity mutations (audit config and exclusion) follow
> `enable_per_project_apis` and skip the service-account project, like the
> per-project APIs.
>
> Migrating from the gcloud onboarding script? It creates the same
> `hush-vertex-non-agent-data-access` exclusion, so terraform will fail with
> `alreadyExists` — import it first
> (`terraform import 'module.project_onboard["PROJECT"].google_logging_project_exclusion.vertex_non_agent_data_access[0] projects/PROJECT/exclusions/hush-vertex-non-agent-data-access'`)
> or delete it and let terraform recreate it.

> `roles/cloudasset.viewer` and org-level `roles/browser` are always granted.
>
> An organization does not accept `roles/iam.roleViewer`, so in `organization` scope `roles/iam.organizationRoleViewer` is bound in its place.

### APIs enabled

With `enable_per_project_apis` (default `true`) the module enables, on every
monitored project and on the service-account project, the APIs the enabled
features call. An API is never disabled, neither when a feature is turned off
nor on `terraform destroy`, since it may have been in use before.

| Feature | APIs |
|---------|------|
| always | `cloudasset.googleapis.com` |
| iam_readonly | `iam.googleapis.com`, `monitoring.googleapis.com`, `policyanalyzer.googleapis.com` |
| secret_manager_readonly | `secretmanager.googleapis.com` |
| gcs_tf_state_readonly | `storage.googleapis.com` |
| artifact_registry_readonly | `artifactregistry.googleapis.com` |
| entitlements_readonly | `iam.googleapis.com` |
| certificates_readonly | none |
| vertex_agents_readonly | `aiplatform.googleapis.com`, `policyanalyzer.googleapis.com` (also with `enable_per_project_apis = false`) |
| mcp_registry_readonly | `apihub.googleapis.com`, `policyanalyzer.googleapis.com` (also with `enable_per_project_apis = false`) |

`secretmanager.googleapis.com` and `artifactregistry.googleapis.com` cannot be
enabled on a project without a billing account. They are left out on such
projects, which are listed in the `projects_without_billing` output; the
features that call them return nothing there.

The service-account project also gets `cloudresourcemanager.googleapis.com`,
`cloudasset.googleapis.com`, `monitoring.googleapis.com` and
`policyanalyzer.googleapis.com` in every configuration.

### Overrides

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| hush_service_account_email | Email of the Hush SA for impersonation. | `string` | `"hushsecurity@hush-security-integration.iam.gserviceaccount.com"` | no |

## Outputs

| Name | Description |
|------|-------------|
| service_account_email | Email of the Hush onboarding service account. |
| service_account_id | Full resource ID of the service account. |
| onboarded_project_ids | List of project IDs that were onboarded. |
| projects_without_billing | Onboarded projects without a billing account, with the APIs not enabled on each for that reason. |

## Integration

1. In the Hush Security dashboard, go to Integrations > GCP and create a new integration.
2. Copy the Terraform snippet into your TF configuration.
3. Run `terraform apply` to provision the service account and IAM bindings.
4. Copy the `service_account_email` output and provide it in Hush Security UI to complete the integration.


Hush Security will use service account impersonation (keyless) to access the onboarded projects.

## License

Copyright Hush Security. All rights reserved.
