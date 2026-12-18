# The provider validates UIDP format, so mocked IDs must look real.
mock_provider "chainguard" {
  mock_resource "chainguard_image_repo" {
    defaults = { id = "0123456789abcdef0123456789abcdef01234567/0123456789abcdef" }
  }
  mock_resource "chainguard_image_overlay" {
    defaults = { id = "0123456789abcdef0123456789abcdef01234567/fedcba9876543210" }
  }
}

# The root's chainguard_group lookup can't be mocked (its id isn't computed),
# so these run against the submodules.
variables {
  parent_id       = "0123456789abcdef0123456789abcdef01234567"
  organization_id = "0123456789abcdef0123456789abcdef01234567"
  name            = "python"
  catalog_source  = "python"
}

# modules/overlay-config

run "config_packages_only" {
  command = plan

  module {
    source = "./modules/overlay-config"
  }

  variables {
    overlay = { contents = { packages = ["curl", "jq"] } }
  }

  assert {
    condition     = output.packages == tolist(["curl", "jq"]) && output.config == null
    error_message = "packages-only overlay should use packages"
  }
}

run "config_all_fields" {
  command = plan

  module {
    source = "./modules/overlay-config"
  }

  variables {
    overlay = {
      contents = {
        packages             = ["py{{major}}.{{minor}}-pytest"]
        runtime_repositories = ["https://apk.example.com/a"]
        runtime_keyring      = [{ name = "a.rsa.pub", content = "KEY-A" }]
      }
      environment = { TZ = "UTC" }
      annotations = { "com.example/org" = "example-corp" }
      accounts = {
        run_as = "65532"
        users  = [{ username = "app", uid = 1000, home_dir = "/home/app" }]
        groups = [{ groupname = "app", gid = 1000, members = ["app"] }]
      }
      certificates = {
        additional = [{ name = "corp", content = "PEM" }]
        providers  = ["ca-certificates"]
      }
    }
  }

  assert {
    condition     = output.packages == null
    error_message = "a full overlay should use config"
  }
  assert {
    condition = jsondecode(output.config) == {
      contents = {
        packages             = ["py{{major}}.{{minor}}-pytest"]
        runtime_repositories = ["https://apk.example.com/a"]
        runtime_keyring      = [{ name = "a.rsa.pub", content = "KEY-A" }]
      }
      environment = { TZ = "UTC" }
      annotations = { "com.example/org" = "example-corp" }
      accounts = {
        run_as = "65532"
        users  = [{ username = "app", uid = 1000, home_dir = "/home/app" }]
        groups = [{ groupname = "app", gid = 1000, members = ["app"] }]
      }
      certificates = {
        additional = [{ name = "corp", content = "PEM" }]
        providers  = ["ca-certificates"]
      }
    }
    error_message = "API config wrong: ${output.config}"
  }
}

run "config_rejects_run_as_only" {
  command = plan

  module {
    source = "./modules/overlay-config"
  }

  variables {
    overlay = { accounts = { run_as = "1000" } }
  }

  expect_failures = [var.overlay]
}

run "config_rejects_duplicate_names" {
  command = plan

  module {
    source = "./modules/overlay-config"
  }

  variables {
    overlay = { certificates = { additional = [{ name = "a", content = "1" }, { name = "a", content = "2" }] } }
  }

  expect_failures = [var.overlay]
}

run "config_rejects_unknown_keys" {
  command = plan

  module {
    source = "./modules/overlay-config"
  }

  variables {
    overlay = { contents = { pacakges = ["curl"], packages = ["jq"] }, accounts = { users = [{ username = "app", home_directory = "/home/app" }] } }
    raw     = { contents = { pacakges = ["curl"], packages = ["jq"] }, accounts = { users = [{ username = "app", home_directory = "/home/app" }] } }
    label   = "repos/x.yaml overlay"
  }

  expect_failures = [output.packages]
}

run "config_rejects_reserved_env" {
  command = plan

  module {
    source = "./modules/overlay-config"
  }

  variables {
    overlay = { environment = { CHAINGUARD_FOO = "x" } }
  }

  expect_failures = [var.overlay]
}

run "config_rejects_reserved_annotation" {
  command = plan

  module {
    source = "./modules/overlay-config"
  }

  variables {
    overlay = { annotations = { "org.opencontainers.image.title" = "x" } }
  }

  expect_failures = [var.overlay]
}

# modules/image-repo

run "own_overlays" {
  command = plan

  module {
    source = "./modules/image-repo"
  }

  variables {
    overlay     = { contents = { packages = ["curl", "jq"] } }
    dev_overlay = { environment = { DEBUG = "1" } }
  }

  assert {
    condition     = chainguard_image_repo.this.sync_config.source == "python"
    error_message = "wrong source"
  }
  assert {
    condition     = chainguard_image_overlay.this["all"].name == "python" && chainguard_image_overlay.this["all"].packages == tolist(["curl", "jq"])
    error_message = "overlay wrong"
  }
  assert {
    condition     = chainguard_image_overlay.this["dev"].name == "python dev" && jsondecode(chainguard_image_overlay.this["dev"].config) == { environment = { DEBUG = "1" } }
    error_message = "dev overlay wrong"
  }
  assert {
    condition     = chainguard_image_overlay_binding.this["all"].tag_selector.kind == "ALL" && chainguard_image_overlay_binding.this["dev"].tag_selector.variant_type == "DEV"
    error_message = "selectors wrong"
  }
}

run "shared_bindings" {
  command = plan

  module {
    source = "./modules/image-repo"
  }

  variables {
    shared_bindings = {
      common      = { overlay_id = "0123456789abcdef0123456789abcdef01234567/aaaaaaaaaaaaaaaa", kind = "ALL" }
      debug-tools = { overlay_id = "0123456789abcdef0123456789abcdef01234567/bbbbbbbbbbbbbbbb", kind = "VARIANT" }
      pip         = { overlay_id = "0123456789abcdef0123456789abcdef01234567/cccccccccccccccc", kind = "EXACT", tag = "3.10" }
    }
  }

  assert {
    condition     = length(chainguard_image_overlay.this) == 0
    error_message = "subscribing alone should create no overlays of the repo's own"
  }
  assert {
    condition = (
      chainguard_image_overlay_binding.shared["common"].overlay_id == "0123456789abcdef0123456789abcdef01234567/aaaaaaaaaaaaaaaa" &&
      chainguard_image_overlay_binding.shared["common"].tag_selector.kind == "ALL" &&
      chainguard_image_overlay_binding.shared["debug-tools"].tag_selector.kind == "VARIANT" &&
      chainguard_image_overlay_binding.shared["debug-tools"].tag_selector.variant_type == "DEV"
    )
    error_message = "shared bindings wrong"
  }
  assert {
    condition = (
      chainguard_image_overlay_binding.shared["pip"].overlay_id == "0123456789abcdef0123456789abcdef01234567/cccccccccccccccc" &&
      chainguard_image_overlay_binding.shared["pip"].tag_selector.kind == "EXACT" &&
      chainguard_image_overlay_binding.shared["pip"].tag_selector.tags == tolist(["3.10"])
    )
    error_message = "shared tag binding wrong"
  }
}

run "rejects_invalid_shared_tag" {
  command = plan

  module {
    source = "./modules/image-repo"
  }

  variables {
    shared_bindings = { pip = { overlay_id = "0123456789abcdef0123456789abcdef01234567/cccccccccccccccc", kind = "EXACT", tag = "-bad" } }
  }

  expect_failures = [var.shared_bindings]
}

run "overlay_name_and_parent" {
  command = plan

  module {
    source = "./modules/image-repo"
  }

  variables {
    parent_id    = "0123456789abcdef0123456789abcdef01234567/1111111111111111"
    overlay_name = "custom..team..python"
    overlay      = { contents = { packages = ["curl"] } }
    dev_overlay  = { contents = { packages = ["strace"] } }
  }

  assert {
    condition     = chainguard_image_repo.this.parent_id == "0123456789abcdef0123456789abcdef01234567/1111111111111111"
    error_message = "repo should be in the folder"
  }
  assert {
    condition     = chainguard_image_overlay.this["all"].parent_id == "0123456789abcdef0123456789abcdef01234567" && chainguard_image_overlay.this["all"].name == "custom..team..python" && chainguard_image_overlay.this["dev"].name == "custom..team..python dev"
    error_message = "overlays should be on the organization, named after the path"
  }
}

run "rejects_overlay_name_with_space" {
  command = plan

  module {
    source = "./modules/image-repo"
  }

  variables {
    overlay_name = "a b"
  }

  expect_failures = [var.overlay_name]
}

run "tag_overlays" {
  command = plan

  module {
    source = "./modules/image-repo"
  }

  variables {
    tag_overlays = {
      "3.10"       = { contents = { packages = ["py3.10-pip"] } }
      "Latest-dev" = { environment = { TZ = "UTC" } }
    }
  }

  assert {
    condition     = chainguard_image_overlay.this["tag:3.10"].name == "python tag 3.10" && chainguard_image_overlay.this["tag:Latest-dev"].name == "python tag latest-dev"
    error_message = "tag overlay names wrong"
  }
  assert {
    condition     = chainguard_image_overlay_binding.this["tag:3.10"].tag_selector.kind == "EXACT" && chainguard_image_overlay_binding.this["tag:3.10"].tag_selector.tags == tolist(["3.10"])
    error_message = "tag binding wrong"
  }
  assert {
    condition     = chainguard_image_overlay_binding.this["tag:Latest-dev"].tag_selector.tags == tolist(["Latest-dev"])
    error_message = "binding should keep the tag's case"
  }
}

run "rejects_invalid_tag" {
  command = plan

  module {
    source = "./modules/image-repo"
  }

  variables {
    tag_overlays = { "-bad" = { contents = { packages = ["a"] } } }
  }

  expect_failures = [var.tag_overlays]
}

run "rejects_tags_differing_by_case" {
  command = plan

  module {
    source = "./modules/image-repo"
  }

  variables {
    tag_overlays = {
      "latest" = { contents = { packages = ["a"] } }
      "LATEST" = { contents = { packages = ["a"] } }
    }
  }

  expect_failures = [var.tag_overlays]
}

run "no_overlays" {
  command = plan

  module {
    source = "./modules/image-repo"
  }

  assert {
    condition     = length(chainguard_image_overlay.this) == 0 && length(chainguard_image_overlay_binding.this) == 0 && length(chainguard_image_overlay_binding.shared) == 0
    error_message = "expected a plain repo"
  }
}
