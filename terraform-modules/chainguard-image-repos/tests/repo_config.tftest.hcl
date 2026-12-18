# modules/repo-config against fixture directories. It creates no resources,
# so no provider is involved.

run "valid" {
  command = plan

  module {
    source = "./modules/repo-config"
  }

  variables {
    repos_dir        = "tests/fixtures/valid/repos"
    overlays_dir     = "tests/fixtures/valid/overlays"
    reserved_folders = ["charts"]
  }

  assert {
    condition     = output.errors == []
    error_message = "unexpected errors: ${jsonencode(output.errors)}"
  }
  assert {
    condition     = keys(output.repos) == ["commented", "dashes", "team/nested", "typed"]
    error_message = "repos: ${jsonencode(keys(output.repos))}"
  }
  assert {
    condition     = output.repos["commented"].bindings == [] && output.repos["commented"].overlay == null
    error_message = "keys left with no value should be unset"
  }
  assert {
    condition     = output.repos["dashes"].source == "dashes" && output.bindings["dashes"] == {}
    error_message = "a file with only a source should be the catalog image unchanged"
  }
  assert {
    condition = (
      output.repos["team/nested"].folder == "team" &&
      output.repos["team/nested"].source == "python" &&
      keys(output.repos["team/nested"].tag_overlays) == ["3.13"]
    )
    error_message = "nested repo wrong: ${jsonencode(output.repos["team/nested"])}"
  }
  assert {
    condition = (
      output.bindings["team/nested"]["debug"].kind == "VARIANT" &&
      output.bindings["team/nested"]["common"].kind == "EXACT" &&
      output.bindings["team/nested"]["common"].tag == "3.10"
    )
    error_message = "bindings wrong: ${jsonencode(output.bindings["team/nested"])}"
  }
  assert {
    condition     = output.effective["typed"]["all"].environment == { PORT = "8080" }
    error_message = "effective overlay wrong: ${jsonencode(output.effective["typed"])}"
  }
}

run "broken" {
  command = plan

  module {
    source = "./modules/repo-config"
  }

  variables {
    repos_dir        = "tests/fixtures/broken/repos"
    overlays_dir     = "tests/fixtures/broken/overlays"
    reserved_folders = ["charts"]
  }

  assert {
    condition = alltrue([
      for expected in [
        "repos/list.yaml: must be a mapping of keys",
        "repos/empty.yaml: source is required",
        "repos/redis.yml: only .yaml files are read",
        "overlays/sub/nested.yaml: only .yaml files directly in overlays/ are read",
        "repos/misspelt.yaml: unknown key bindngs",
        "repos/scalar.yaml: bindings must be a list of overlay names",
        "repos/unquoted.yaml: quote the key 3.10",
        "repos/unquoted.yaml: quote the key 1.0",
        "repos/a/b/c/d/deep.yaml: nested more than 3 folders deep",
        "repos/Bad_Name.yaml: name must be",
        "repos/charts/: folder already exists outside this configuration",
        "repos/tags.yaml: -bad isn't a valid tag",
        "repos/tags.yaml: tag_overlays has tags differing only by case",
        "repos/missing.yaml: no overlays/nope.yaml to bind",
        "repos/twice.yaml: common is bound more than once",
        "repos/conflict.yaml all: environment TZ differs between overlays/common.yaml and repos/conflict.yaml overlay",
        "repos/conflict.yaml all: accounts.run_as differs",
      ] : anytrue([for e in output.errors : startswith(e, expected)])
    ])
    error_message = "missing an expected error; got: ${jsonencode(output.errors)}"
  }
  assert {
    condition     = length(output.errors) == 17
    error_message = "expected 17 errors, got ${length(output.errors)}: ${jsonencode(output.errors)}"
  }
}
