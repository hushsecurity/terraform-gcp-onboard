data "google_projects" "org" {
  count  = var.project_ids == null ? 1 : 0
  filter = "parent.id:${var.gcp_organization_id} parent.type:organization lifecycleState:ACTIVE"
}

data "google_folders" "level1" {
  count     = var.project_ids == null ? 1 : 0
  parent_id = "organizations/${var.gcp_organization_id}"
}

# Folders are walked three levels below the organization; each level lists
# the folders of the one above it.
data "google_folders" "level2" {
  for_each  = toset(local.folders_level1)
  parent_id = each.value
}

data "google_folders" "level3" {
  for_each  = toset(local.folders_level2)
  parent_id = each.value
}

# Projects directly under any discovered folder.
data "google_projects" "in_folder" {
  for_each = var.project_ids == null ? toset(local.all_folder_numeric_ids) : []
  filter   = "parent.id:${each.value} parent.type:folder lifecycleState:ACTIVE"
}
