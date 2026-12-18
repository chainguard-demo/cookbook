# image-repo

Creates one Chainguard image repo that syncs from a catalog image, the repo's
own overlays, and bindings for its own and any shared overlays.

The repo's own overlays are named `<overlay_name>`, `<overlay_name> dev` and
`<overlay_name> tag <tag>`, and bound to all tags, the `DEV` variant and each
exact tag. Overlays are validated and converted by
[`overlay-config`](../overlay-config).

## Inputs

| Variable | Description |
|---|---|
| `parent_id` | UIDP of the organization or folder that owns the repo |
| `organization_id` | UIDP of the organization, which owns the overlays; the API rejects overlays on a folder |
| `name` | Repo name in your registry |
| `catalog_source` | Catalog image to sync from; `source` is reserved in module blocks |
| `label` | Where the repo is configured, for error messages; defaults to `name` |
| `overlay_name` | Name of the repo's overlay, unique in the organization and without spaces; defaults to `name` |
| `overlay` | The repo's own overlay, applied to every tag |
| `dev_overlay` | The repo's own overlay for `-dev` tags |
| `tag_overlays` | Map of exact tag to overlay |
| `shared_bindings` | Shared overlays to bind, by name: `overlay_id`, and `kind` `ALL`, `VARIANT` or `EXACT` with a `tag` |

An overlay can be bound to a repo only once, so `shared_bindings` is keyed by
overlay name and changing an entry's kind or tag updates that binding in
place. Overlays bound to the same tags must not set the same key to different
values, or the API rejects the binding.

## Outputs

| Output | Description |
|---|---|
| `id` | Repo UIDP |
| `overlay_id` | UIDP of `overlay`, or null if unset |
| `dev_overlay_id` | UIDP of `dev_overlay`, or null if unset |
| `tag_overlay_ids` | UIDPs of `tag_overlays`, keyed by tag |
