output "id" {
  description = "UIDP of the repo."
  value       = chainguard_image_repo.this.id
}

output "overlay_id" {
  description = "UIDP of the overlay applied to every tag, or null if overlay is unset."
  value       = try(chainguard_image_overlay.this["all"].id, null)
}

output "dev_overlay_id" {
  description = "UIDP of the overlay applied to \"-dev\" tags, or null if dev_overlay is unset."
  value       = try(chainguard_image_overlay.this["dev"].id, null)
}

output "tag_overlay_ids" {
  description = "UIDPs of the per-tag overlays, keyed by tag."
  value       = { for t in keys(var.tag_overlays) : t => chainguard_image_overlay.this["tag:${t}"].id }
}
