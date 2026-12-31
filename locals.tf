locals {
  # ACTIVE folder resource names (e.g. "folders/123") per nesting level.
  folders_level1 = var.project_ids == null ? [
    for f in data.google_folders.level1[0].folders : f.name if f.state == "ACTIVE"
  ] : []
  folders_level2 = flatten([
    for fs in values(data.google_folders.level2) : [
      for f in fs.folders : f.name if f.state == "ACTIVE"
    ]
  ])
  folders_level3 = flatten([
    for fs in values(data.google_folders.level3) : [
      for f in fs.folders : f.name if f.state == "ACTIVE"
    ]
  ])

  all_folder_resource_names = distinct(concat(
    local.folders_level1,
    local.folders_level2,
    local.folders_level3,
  ))

  # Numeric folder ids (e.g. "123") used for `parent.id:` filter on google_projects.
  all_folder_numeric_ids = [
    for n in local.all_folder_resource_names : trimprefix(n, "folders/")
  ]

  # Project discovery: explicit list or auto-discovered (minus exclusions).
  # Auto-discovery walks the org and folders up to three levels down.
  discovered_project_ids = var.project_ids == null ? distinct(concat(
    [for p in data.google_projects.org[0].projects : p.project_id],
    flatten([
      for ps in values(data.google_projects.in_folder) : [
        for p in ps.projects : p.project_id
      ]
    ]),
  )) : []

  target_project_ids = var.project_ids != null ? var.project_ids : [
    for id in local.discovered_project_ids : id
    if !contains(var.excluded_project_ids, id)
    && length(regexall("^sys-[0-9]+$", id)) == 0
  ]

  # Service account placement: always explicit (required variable)
  service_account_project_id = var.service_account_project_id

  # Service account naming — tied to Hush integration ID when provided, otherwise random
  service_account_id = var.hush_integration_id != null ? "hush-${lower(var.hush_integration_id)}" : "hush-${random_id.suffix[0].hex}"

  # Service account identity
  iam_member = "serviceAccount:${google_service_account.hush.email}"

  # extra roles/APIs shared by both agent features
  agents_enabled = var.vertex_agents_readonly || var.mcp_registry_readonly

  # APIs the enabled features call. cloudasset backs every feature's resource
  # listing, so it is on whatever is enabled.
  feature_apis = distinct(concat(
    ["cloudasset.googleapis.com"],
    var.iam_readonly ? [
      "iam.googleapis.com",
      "monitoring.googleapis.com",
      "policyanalyzer.googleapis.com",
    ] : [],
    var.secret_manager_readonly ? ["secretmanager.googleapis.com"] : [],
    var.gcs_tf_state_readonly ? ["storage.googleapis.com"] : [],
    var.artifact_registry_readonly ? ["artifactregistry.googleapis.com"] : [],
    var.entitlements_readonly ? ["iam.googleapis.com"] : [],
  ))

  # APIs that must be enabled on every monitored project
  per_project_apis = distinct(concat(
    var.enable_per_project_apis ? local.feature_apis : [],
    var.vertex_agents_readonly ? ["aiplatform.googleapis.com"] : [],
    var.mcp_registry_readonly ? ["apihub.googleapis.com"] : [],
    local.agents_enabled ? ["policyanalyzer.googleapis.com"] : [],
  ))

  # Build role list from feature toggles
  iam_roles = compact([
    "roles/cloudasset.viewer",
    var.iam_readonly ? "roles/iam.securityReviewer" : "",
    var.iam_readonly ? "roles/iam.roleViewer" : "",
    var.iam_readonly ? "roles/logging.viewer" : "",
    var.iam_readonly ? "roles/monitoring.viewer" : "",
    var.iam_readonly ? "roles/policyanalyzer.activityAnalysisViewer" : "",
    var.iam_readonly ? "roles/serviceusage.serviceUsageConsumer" : "",
    var.secret_manager_readonly ? "roles/secretmanager.viewer" : "",
    var.secret_manager_readonly ? "roles/secretmanager.secretAccessor" : "",
    var.gcs_tf_state_readonly ? "roles/storage.objectViewer" : "",
    var.artifact_registry_readonly ? "roles/artifactregistry.reader" : "",
    var.vertex_agents_readonly ? "roles/aiplatform.viewer" : "", # Vertex AI
    var.mcp_registry_readonly ? "roles/apihub.viewer" : "",      # API Hub
    var.entitlements_readonly ? "roles/iam.roleViewer" : "",     # custom role definitions
    var.certificates_readonly ? "roles/iam.securityReviewer" : "",
    local.agents_enabled ? "roles/serviceusage.serviceUsageConsumer" : "",
    local.agents_enabled ? "roles/iam.securityReviewer" : "",
    local.agents_enabled ? "roles/logging.viewer" : "",
    local.agents_enabled ? "roles/policyanalyzer.activityAnalysisViewer" : "",
  ])

  # the roles go to one place: the organization, or each onboarded project
  organization_scope = var.onboarding_scope == "organization"
  # an organization rejects roles/iam.roleViewer as not supported, and
  # roles/iam.organizationRoleViewer reads the same there
  organization_role_equivalents = {
    "roles/iam.roleViewer" = "roles/iam.organizationRoleViewer"
  }
  # folder and organization policies are readable only from the organization
  entitlements_organization_roles = var.entitlements_readonly ? ["roles/iam.securityReviewer"] : []
  organization_roles = local.organization_scope ? distinct([
    for role in concat(local.iam_roles, local.entitlements_organization_roles) :
    lookup(local.organization_role_equivalents, role, role)
  ]) : []
  project_roles = local.organization_scope ? [] : local.iam_roles
}
