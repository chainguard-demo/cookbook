output "repo_ids" {
  description = "Repo UIDPs, keyed by path under repos/, e.g. custom/team/python."
  value       = { for k, r in module.repo : k => r.id }

  precondition {
    condition     = length(module.config.errors) == 0
    error_message = "Fix these in repos/ and overlays/:\n  ${join("\n  ", module.config.errors)}"
  }
}

output "folder_ids" {
  description = "Folder UIDPs, keyed by path under repos/."
  value       = local.folder_ids
}

output "shared_overlay_ids" {
  description = "UIDPs of the overlays in overlays/, keyed by name."
  value       = { for n, o in chainguard_image_overlay.shared : n => o.id }
}

output "effective_overlays" {
  description = "Per repo path and selector (all, dev, or tag <tag>), what the images get from all overlays bound with that selector combined, and which files they come from. dev and tag selectors layer on top of all."
  value       = module.config.effective
}

output "overlay_ids" {
  description = "Overlay UIDPs, keyed by repo path, for repos with an overlay."
  value       = { for k, r in module.repo : k => r.overlay_id if r.overlay_id != null }
}

output "dev_overlay_ids" {
  description = "Dev overlay UIDPs, keyed by repo path, for repos with a dev_overlay."
  value       = { for k, r in module.repo : k => r.dev_overlay_id if r.dev_overlay_id != null }
}

output "tag_overlay_ids" {
  description = "Per-tag overlay UIDPs, keyed by repo path and then tag, for repos with tag_overlays."
  value       = { for k, r in module.repo : k => r.tag_overlay_ids if length(r.tag_overlay_ids) > 0 }
}
