variable "repos_dir" {
  description = "Directory of per-image YAML files; subdirectories are folders."
  type        = string
}

variable "overlays_dir" {
  description = "Directory of shared overlay YAML files."
  type        = string
}

variable "reserved_folders" {
  description = "Top-level folder names that repos_dir may not use."
  type        = list(string)
  default     = []
}
