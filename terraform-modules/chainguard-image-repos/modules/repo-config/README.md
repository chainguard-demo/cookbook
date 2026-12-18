# repo-config

Reads the per-image YAML files and shared overlays, normalises them, and
reports every problem it finds. It creates no resources, so it can be tested
against fixture directories without a provider.

A key left with no value, such as a list whose items are all commented out,
is treated as unset rather than failing the plan.

## Inputs

| Variable | Description |
|---|---|
| `repos_dir` | Directory of per-image YAML files; subdirectories are folders |
| `overlays_dir` | Directory of shared overlay YAML files |
| `reserved_folders` | Top-level folder names `repos_dir` may not use |

## Outputs

| Output | Description |
|---|---|
| `repos` | Each repo by path: name, folder, depth, source, its own overlays and binding lists |
| `shared_overlays` | Each shared overlay by name, as written |
| `bindings` | Per repo path, the shared overlays it binds: name to `kind` and `tag` |
| `folder_paths` | Every folder path a repo needs, parents included |
| `effective` | Per repo path and selector, what its bound overlays add up to and where they come from |
| `errors` | Every problem found, each naming its file; empty when the configuration is valid |

`errors` covers files that aren't mappings or `.yaml`, unknown keys,
malformed binding lists, unquoted number-like keys, names that aren't OCI
path components, repos nested more than three folders deep, reserved
folders, invalid or case-colliding tags, bindings to missing overlays,
overlays bound more than once, and overlays on the same tags that set a key
to different values. Unknown keys inside an overlay are reported by
[`overlay-config`](../overlay-config).
