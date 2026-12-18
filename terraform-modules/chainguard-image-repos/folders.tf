# One resource per level because a for_each resource can't reference its own
# instances. Raising max_depth in modules/repo-config needs another level here.
resource "chainguard_group" "folder_l1" {
  for_each = toset([for f in module.config.folder_paths : f if length(split("/", f)) == 1])

  name        = each.key
  description = "Managed by Terraform."
  parent_id   = data.chainguard_group.org.id
}

resource "chainguard_group" "folder_l2" {
  for_each = toset([for f in module.config.folder_paths : f if length(split("/", f)) == 2])

  name        = basename(each.key)
  description = "Managed by Terraform."
  parent_id   = chainguard_group.folder_l1[dirname(each.key)].id
}

resource "chainguard_group" "folder_l3" {
  for_each = toset([for f in module.config.folder_paths : f if length(split("/", f)) == 3])

  name        = basename(each.key)
  description = "Managed by Terraform."
  parent_id   = chainguard_group.folder_l2[dirname(each.key)].id
}

locals {
  folder_ids = merge(
    { for f, g in chainguard_group.folder_l1 : f => g.id },
    { for f, g in chainguard_group.folder_l2 : f => g.id },
    { for f, g in chainguard_group.folder_l3 : f => g.id },
  )
}
