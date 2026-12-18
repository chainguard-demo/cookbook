# One file per repo under repos/, where directories are folders and the
# filename is the repo name, and one file per shared overlay under overlays/.
module "config" {
  source = "./modules/repo-config"

  repos_dir        = "${path.module}/repos"
  overlays_dir     = "${path.module}/overlays"
  reserved_folders = var.reserved_folders
}
