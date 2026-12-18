data "chainguard_group" "org" {
  name = var.organization
}

module "shared_config" {
  source   = "./modules/overlay-config"
  for_each = module.config.shared_overlays

  overlay = each.value
  raw     = each.value
  label   = "overlays/${each.key}.yaml"
}

# Each overlays/ file is one overlay, bound to every repo that binds it. The
# leading "_" keeps the name apart from repo overlays, which start with a
# letter or digit.
resource "chainguard_image_overlay" "shared" {
  for_each = module.config.shared_overlays

  parent_id = data.chainguard_group.org.id
  name      = "_${each.key}"
  packages  = module.shared_config[each.key].packages
  config    = module.shared_config[each.key].config
}

module "repo" {
  source = "./modules/image-repo"
  # Repos nested too deeply have no folder to go in; output.repo_ids reports
  # them with the other errors.
  for_each = { for p, r in module.config.repos : p => r if r.depth <= 3 }

  parent_id      = each.value.folder == "" ? data.chainguard_group.org.id : local.folder_ids[each.value.folder]
  name           = each.value.name
  catalog_source = each.value.source
  label          = "repos/${each.key}.yaml"

  # The API only accepts overlays on the organization, so their names must be
  # unique across folders. The path's folders are joined with "..", which no
  # OCI path component contains: custom/team/python becomes custom..team..python.
  organization_id = data.chainguard_group.org.id
  overlay_name    = replace(each.key, "/", "..")

  overlay      = each.value.overlay
  dev_overlay  = each.value.dev_overlay
  tag_overlays = each.value.tag_overlays

  # Shared overlays are bound, not merged, so they and the repo's own overlays
  # must not conflict; modules/repo-config checks that at plan time.
  shared_bindings = {
    for n, b in module.config.bindings[each.key] : n => merge(b, { overlay_id = chainguard_image_overlay.shared[n].id })
  }

}
