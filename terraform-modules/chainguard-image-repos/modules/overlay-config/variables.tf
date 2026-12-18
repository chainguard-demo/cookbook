variable "overlay" {
  description = "An overlay in the API's CustomOverlay shape, the same shape chainctl images overlays create -f accepts."

  # The only declaration of the overlay type; keep it in step with
  # repos/schema.json and the key checks in repos.tf.
  type = object({
    contents = optional(object({
      packages             = optional(list(string), [])
      runtime_repositories = optional(list(string), [])
      runtime_keyring      = optional(list(object({ name = string, content = string })), [])
    }), {})
    environment = optional(map(string), {})
    annotations = optional(map(string), {})
    accounts = optional(object({
      run_as = optional(string)
      users = optional(list(object({
        username   = string
        uid        = optional(number)
        gid        = optional(number)
        group_name = optional(string)
        shell      = optional(string)
        home_dir   = optional(string)
      })), [])
      groups = optional(list(object({
        groupname = string
        gid       = optional(number)
        members   = optional(list(string), [])
      })), [])
    }), {})
    certificates = optional(object({
      additional = optional(list(object({ name = string, content = string })), [])
      providers  = optional(list(string), [])
    }), {})
  })

  # The API rejects an overlay whose only customization is run_as.
  validation {
    condition = anytrue([
      length(var.overlay.contents.packages) > 0, length(var.overlay.contents.runtime_repositories) > 0,
      length(var.overlay.contents.runtime_keyring) > 0, length(var.overlay.environment) > 0,
      length(var.overlay.annotations) > 0, length(var.overlay.accounts.users) > 0,
      length(var.overlay.accounts.groups) > 0, length(var.overlay.certificates.additional) > 0,
      length(var.overlay.certificates.providers) > 0,
    ])
    error_message = "An overlay must set at least one field other than accounts.run_as."
  }

  validation {
    condition     = alltrue([for k in keys(var.overlay.environment) : !startswith(k, "CHAINGUARD_")])
    error_message = "Environment variable names may not start with CHAINGUARD_."
  }

  validation {
    condition     = alltrue([for k in keys(var.overlay.annotations) : !startswith(k, "dev.chainguard.") && !startswith(k, "org.opencontainers.")])
    error_message = "Annotation keys may not start with dev.chainguard. or org.opencontainers."
  }

  # The API rejects duplicate names within each of these lists.
  validation {
    condition = alltrue([
      for names in [
        var.overlay.contents.runtime_keyring[*].name,
        var.overlay.accounts.users[*].username,
        var.overlay.accounts.groups[*].groupname,
        var.overlay.certificates.additional[*].name,
      ] : length(distinct(names)) == length(names)
    ])
    error_message = "Names in contents.runtime_keyring, accounts.users, accounts.groups and certificates.additional must be unique within each list."
  }
}

variable "raw" {
  description = "The same overlay, untyped. Type conversion silently drops unknown keys, so comparing the two is how misspellings are caught. Omit to skip the check."
  type        = any
  default     = null
}

variable "label" {
  description = "Where the overlay came from, for error messages."
  type        = string
  default     = "overlay"
}
