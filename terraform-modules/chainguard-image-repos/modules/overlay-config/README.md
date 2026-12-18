# overlay-config

Validates a Custom Assembly overlay and converts it into the arguments
`chainguard_image_overlay` takes. It creates no resources.

The overlay is written in the same YAML schema that
[`chainctl` accepts](https://www.chainguard.dev/docs/chainguard/containers/custom-assembly/custom-assembly-chainctl).
This module is the only place its type is declared.

## Inputs

| Variable | Description |
|---|---|
| `overlay` | The overlay to convert |
| `raw` | The same overlay, untyped, to check for unknown keys; omit to skip |
| `label` | Where the overlay came from, for error messages |

Type conversion silently drops keys the type doesn't declare, so passing the
overlay a second time as `raw` is how misspelled keys are caught. The
overlay is also rejected if it sets nothing but `accounts.run_as`, sets an
environment variable starting with `CHAINGUARD_` or an annotation starting
with `dev.chainguard.` or `org.opencontainers.`, or repeats a name within
`contents.runtime_keyring`, `accounts.users`, `accounts.groups` or
`certificates.additional`. The API rejects each of these.

## Outputs

The provider accepts exactly one of `packages` or `config`, so one of these
is always null.

| Output | Description |
|---|---|
| `packages` | The overlay's packages, when that's all it sets |
| `config` | The overlay as JSON, with empty fields left out, otherwise |
