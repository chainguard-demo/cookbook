# The provider accepts exactly one of packages or config.

output "packages" {
  description = "Value for chainguard_image_overlay.packages, or null when config is used."
  value       = local.packages_only ? local.o.contents.packages : null

  precondition {
    condition     = length(local.unknown_keys) == 0
    error_message = "${var.label}: unknown keys ${join(", ", local.unknown_keys)}."
  }
}

output "config" {
  description = "Value for chainguard_image_overlay.config, or null when packages is used."
  value       = local.packages_only ? null : jsonencode(local.api_config)
}
