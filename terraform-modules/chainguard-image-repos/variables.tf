variable "organization" {
  description = "Verified Chainguard organization name, e.g. example.com."
  type        = string
}

variable "reserved_folders" {
  description = "Top-level folders that already exist in the organization outside this configuration, such as the charts folder Chainguard uses for Helm charts. Directories in repos/ may not use these names."
  type        = list(string)
  default     = ["charts", "iamguarded-charts"]
}
