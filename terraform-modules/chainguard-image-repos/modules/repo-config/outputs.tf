output "repos" {
  description = "Each repo by path under repos_dir: name, folder, depth, source, overlay, dev_overlay, tag_overlays and its binding lists, with keys left empty treated as unset."
  value       = local.repos
}

output "shared_overlays" {
  description = "Each shared overlay by name, as written."
  value       = local.shared_in
}

output "bindings" {
  description = "Per repo path, the shared overlays it binds: name => { kind, tag }. Unknown names are left out and reported in errors."
  value       = local.bindings
}

output "folder_paths" {
  description = "Every folder path a repo needs, parents included."
  value       = local.folder_paths
}

output "effective" {
  description = "Per repo path and selector (all, dev, or tag <tag>), what its bound overlays add up to and which files they come from."
  value       = local.effective
}

output "errors" {
  description = "Every problem found, each naming its file. Empty when the configuration is valid."
  value = concat(
    local.not_mapping,
    local.unexpected_files,
    local.shape_errors,
    local.unquoted_keys,
    local.name_errors,
    local.binding_errors,
    local.conflicts,
  )
}
