variable "parent_id" {
  description = "UIDP of the Chainguard organization or folder that owns the repo."
  type        = string
}

variable "name" {
  description = "Name of the repo in your registry."
  type        = string
}

variable "catalog_source" {
  description = "Catalog image the repo syncs from, e.g. python or go-fips."
  type        = string
}

variable "organization_id" {
  description = "UIDP of the organization, which owns the repo's overlays: the API only accepts overlays on an organization, even for a repo in a folder."
  type        = string
}

variable "label" {
  description = "Where the repo is configured, for error messages."
  type        = string
  default     = null
}

variable "overlay_name" {
  description = "Name of the repo's overlay, which the dev and tag overlays' names build on. Must be unique in the organization and contain no spaces. Defaults to name."
  type        = string
  default     = null

  validation {
    condition     = var.overlay_name == null ? true : !strcontains(var.overlay_name, " ")
    error_message = "overlay_name must not contain spaces."
  }
}

variable "shared_bindings" {
  description = "Shared overlays to bind, keyed by a stable name such as the overlay's: kind ALL (every tag), VARIANT (\"-dev\" tags) or EXACT (the one tag in tag). An overlay can be bound to a repo only once, so the name is also the binding's key, and changing its kind or tag updates it in place. Overlays on the same tags must not conflict."
  type = map(object({
    overlay_id = string
    kind       = string
    tag        = optional(string)
  }))
  default = {}

  validation {
    condition     = alltrue([for b in values(var.shared_bindings) : contains(["ALL", "VARIANT", "EXACT"], b.kind)])
    error_message = "shared_bindings kind must be ALL, VARIANT or EXACT."
  }

  validation {
    condition = alltrue([
      for b in values(var.shared_bindings) :
      b.kind == "EXACT" ? can(regex("^[A-Za-z0-9_][A-Za-z0-9._-]{0,127}$", b.tag)) : b.tag == null
    ])
    error_message = "shared_bindings tag must be a valid OCI tag for kind EXACT, and unset otherwise."
  }
}

# Overlays are passed through untyped and checked by modules/overlay-config,
# the only place the overlay type is declared. Typing them here as well would
# repeat it three times, since Terraform has no type aliases.

variable "overlay" {
  description = "The repo's own overlay, applied to every tag, in the API's CustomOverlay shape. Omit for none."
  type        = any
  default     = null
}

variable "dev_overlay" {
  description = "The repo's own overlay for its \"-dev\" tags, applied on top of overlay. Omit for none."
  type        = any
  default     = null
}

variable "tag_overlays" {
  description = "Overlays keyed by exact tag, each applied to that tag only, on top of the others."
  type        = any
  default     = {}

  validation {
    condition     = alltrue([for t in keys(var.tag_overlays) : can(regex("^[A-Za-z0-9_][A-Za-z0-9._-]{0,127}$", t))])
    error_message = "tag_overlays keys must be valid OCI tags."
  }

  # Overlay names are lowercase, so tags differing only by case would clash.
  validation {
    condition     = length(distinct([for t in keys(var.tag_overlays) : lower(t)])) == length(var.tag_overlays)
    error_message = "tag_overlays keys must not differ only by case."
  }
}
