# Chainguard Images - Terraform example

An example of using Terraform to manage the provisioning and customization of
images in your Chainguard organization. Images and their customizations are
declared in YAML files, so adding or changing one is a pull request rather
than a Terraform change.

```
.
├── modules
│   ├── image-repo              # one image repo, its own overlays and its bindings
│   ├── overlay-config          # validates an overlay and builds its API arguments
│   └── repo-config             # reads and validates repos/ and overlays/
├── overlays                    # shared overlays that images bind
│   ├── common.yaml             # configuration common to most images
│   ├── debug-tools.yaml
│   ├── pip.yaml
│   └── schema.json
├── repos                       # one YAML file per image
│   ├── custom
│   │   └── team
│   │       └── python.yaml
│   ├── custom-images
│   │   └── python.yaml
│   ├── go-fips.yaml
│   ├── haproxy.yaml
│   ├── memcached.yaml
│   ├── nginx-internal.yaml     # source: nginx
│   ├── perl.yaml
│   ├── python-ci.yaml          # source: python
│   └── schema.json
├── tests
│   ├── fixtures
│   ├── plan.tftest.hcl
│   └── repo_config.tftest.hcl
├── folders.tf                  # creates folders for directories under repos/
├── main.tf                     # creates overlays, calls the submodule per image
├── outputs.tf
├── repos.tf                    # reads repos/ and overlays/ with modules/repo-config
└── variables.tf
```

## Adding images

Add a YAML file under `repos/` named after the image. `source` is the catalog
image it syncs from, and most images also bind the `common` overlay, which
[Customizing images](#customizing-images) explains:

```yaml
# repos/memcached.yaml
# yaml-language-server: $schema=./schema.json
source: memcached
bindings:
  - common
```

A file with only `source`, such as `repos/haproxy.yaml`, syncs the catalog
image unchanged. Only `.yaml` files are read, and the plan fails on anything
else in `repos/`.

A name different from `source` lets you keep several differently customized
images built from the same one:

```yaml
# repos/python-ci.yaml
source: python
```

### Folders

Images can be nested in folders up to three levels deep. Each directory under
`repos/` becomes a folder in the organization, and the image's path includes
it:

| File | Image |
|---|---|
| `repos/perl.yaml` | `cgr.dev/<organization>/perl` |
| `repos/custom-images/python.yaml` | `cgr.dev/<organization>/custom-images/python` |
| `repos/custom/team/python.yaml` | `cgr.dev/<organization>/custom/team/python` |

The folder names `charts/` and `iamguarded-charts/` are reserved, because
Chainguard uses them for Helm charts.

Add any other existing top-level folders in your organization to
`var.reserved_folders`. `chainctl iam folders list <organization>` lists them.

Image and folder names are lowercase letters and digits separated by single
`.`, `_` or `-`.

Folders also scope access: a pull token or role-binding created at a folder
covers that folder and those inside it, and nothing above or beside it.
Pulls, mirrors and Dockerfiles must include the folder path.

## Deleting images

The provider doesn't support deleting repos. Deletes fail deliberately with
an "Image repos cannot be deleted through Terraform" error.

To remove an image, delete its repo with `chainctl` first, then remove its
file:

```bash
chainctl images repos delete <id>
```

`terraform output repo_ids` lists each repo's ID. The next apply finds the
repo gone and removes it from state along with its overlay bindings. If no
files remain in its directory, the apply also removes the folder, whatever
else was created in it outside Terraform. Renaming or moving a file removes
the image at the old path too, so delete that repo the same way.

Removing the file first instead fails the apply after the image's overlay
bindings are already gone, and every later apply fails until the repo is
deleted.

## Customizing images

Images are customized with Custom Assembly overlays.

### Define overlays

Define shared overlays in `overlays/`, one per file, in the same YAML schema that
[`chainctl` accepts](https://www.chainguard.dev/docs/chainguard/containers/custom-assembly/custom-assembly-chainctl).
`overlays/common.yaml` holds the configuration that should be common to most
images, such as the corporate CA certificate and the internal APK mirror:

```yaml
# overlays/common.yaml
# yaml-language-server: $schema=./schema.json
environment:
  TZ: UTC
annotations:
  com.example/org: example-corp
certificates:
  additional:
    - name: corp-root-ca
      content: |
        -----BEGIN CERTIFICATE-----
        ...
contents:
  runtime_repositories:
    - https://artifactory.example.com/artifactory/api/apk/chainguard
```

The certificate and mirror are commented out in the example file because
they are specific to each organization; fill them in with real values. Other
files cover narrower needs, such as `overlays/debug-tools.yaml`:

```yaml
contents:
  packages:
    - strace
    - gdb
```

### Bind overlays to images

List the shared overlays an image takes in its file, by filename.
`bindings:` binds them to every tag, and `dev_bindings:` to the `-dev` tags
only:

```yaml
# repos/perl.yaml
source: perl
bindings:
  - common
dev_bindings:
  - debug-tools
```

`tag_bindings:` binds them to individual tags:

```yaml
# repos/python-ci.yaml
source: python
tag_bindings:
  "3.10":
    - pip
```

An overlay can be bound to an image only once, so the same name can't appear
in more than one of these. An image with no bindings and no overlays of its
own is the catalog image unchanged.

### Repo-specific configuration

For something only one image needs, define a repo-specific overlay in its own
file: `overlay` for every tag, `dev_overlay` for the `-dev` tags, and
`tag_overlays` for individual tags. They apply alongside the shared overlays
bound with the same selector.

```yaml
# repos/python-ci.yaml
source: python
bindings:
  - common
overlay:
  contents:
    packages:
      - git
      - make
      - build-base
      - py{{major}}.{{minor}}-pytest
tag_overlays:
  "3.13":
    contents:
      packages:
        - py3.13-pip
```

For packages named after a language version, write `{{major}}` and
`{{minor}}` in the package name. Chainguard fills them in from each tag's
version when it builds the tag, so 3.12 tags get `py3.12-pytest`. A tag
whose version has no matching package fails to build. In a `[...]` list the
name needs quoting, because braces are YAML syntax there.

Quote keys that look like numbers, such as the tags in `tag_overlays` and
`tag_bindings`: YAML reads an unquoted `3.10` as the number 3.1, so
`terraform plan` rejects them.

## Workflow

Developers change files in `repos/` through pull requests. CI runs
`terraform plan` on the pull request and `terraform apply` on merge, so
developers need no Chainguard credentials or local Terraform. A CODEOWNERS
entry per file or team keeps `overlays/`, the Terraform files and `modules/`
with the platform team.

CI can catch a file removed before its repo was deleted by failing the plan
on the pull request:

```bash
terraform plan -out plan.tfplan -var organization=example.com
terraform show -json plan.tfplan | jq -e '
  [.resource_changes[] | select(.type == "chainguard_image_repo" and (.change.actions | index("delete")))]
  | length == 0' > /dev/null || {
  echo "This change removes an image repo. Delete it with chainctl first; see Deleting images."
  exit 1
}
```

To run it by hand:

```bash
chainctl auth login
terraform init
terraform apply -var organization=example.com
```

## How it works

`repos.tf` reads every `repos/**/*.yaml` and `overlays/*.yaml` with
[`modules/repo-config`](modules/repo-config), which checks them and reports
every problem in one plan error.

`folders.tf` creates a `chainguard_group` for each folder under `repos/`.

`main.tf` creates a `chainguard_image_overlay` for each file in `overlays/`,
validated by [`modules/overlay-config`](modules/overlay-config). It uses
[`modules/image-repo`](modules/image-repo) to create each repo in its folder,
with the repo's own overlays and its overlay bindings.

Overlays always belong to the organization, so their names are unique across
it. Shared overlays are named `_<name>`. A repo's own overlays are named
after its path, with folders joined by `..`: `custom..team..python`,
`custom..team..python dev`, and so on.

## Testing

`tests/` runs the submodules against a mocked provider, and
`modules/repo-config` against the files in `tests/fixtures/`, so it needs no
credentials:

```bash
terraform init
terraform test
```

The root module isn't tested this way: the provider's `chainguard_group` data
source has no computed `id`, so a mock can't supply the organization.

## Known gaps

- The provider can't delete repos, so removing an image takes `chainctl`;
  see [Deleting images](#deleting-images).
- The provider can't change a repo's `source`. It sends back the sync
  expiration without its fractional seconds, which the API rejects as an
  attempt to change it.
- Existing repos can't practically be brought under this configuration: the
  provider leaves an imported repo's `sync_config` out of state, so the next
  apply fails the same way unless it's filled in by hand with
  `terraform state push`. They can stay as they are alongside it.
- The provider can't bind an overlay to every repo in the organization, as
  `chainctl images overlays attach --all-repos` does, so each image lists
  the shared overlays it takes. Overlays belong to the organization, so they
  can't be scoped to a folder either.
- Overlay names share the organization's namespace with overlays created
  outside this configuration, so one created by hand with a name used here,
  such as `perl`, makes the apply fail.
