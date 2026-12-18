# Creates no resources: it reads repos/ and overlays/, normalises them, and
# reports every problem it can find as an error string, so the root can fail
# the plan with all of them at once and this module can be tested without a
# provider.
locals {
  # Folders need one resource per level in folders.tf, so depth is capped.
  max_depth    = 3
  name_pattern = "^[a-z0-9]+([._-][a-z0-9]+)*$"
  tag_pattern  = "^[A-Za-z0-9_][A-Za-z0-9._-]{0,127}$"
  repo_keys    = ["source", "bindings", "dev_bindings", "tag_bindings", "overlay", "dev_overlay", "tag_overlays"]

  repo_text    = { for f in fileset(var.repos_dir, "**/*.yaml") : trimsuffix(f, ".yaml") => file("${var.repos_dir}/${f}") }
  overlay_text = { for f in fileset(var.overlays_dir, "*.yaml") : trimsuffix(f, ".yaml") => file("${var.overlays_dir}/${f}") }

  # yamldecode rejects a file with nothing but comments, which here means
  # "nothing set".
  repo_raw    = { for p, t in local.repo_text : p => yamldecode(length(regexall("(?m)^[ \\t]*[^#\\s]", t)) == 0 ? "{}" : t) }
  overlay_raw = { for n, t in local.overlay_text : n => yamldecode(length(regexall("(?m)^[ \\t]*[^#\\s]", t)) == 0 ? "{}" : t) }

  # A key left with no value, such as a list whose items are all commented
  # out, decodes as null. Dropping nulls makes it mean "unset" rather than
  # crash every expression that reads it. A file that isn't a mapping is
  # reported and treated as empty.
  repos_in  = { for p, r in local.repo_raw : p => try({ for k, v in r : k => v if v != null && can(keys(r)) }, {}) }
  shared_in = { for n, o in local.overlay_raw : n => try({ for k, v in o : k => v if v != null && can(keys(o)) }, {}) }
  not_mapping = concat(
    [for p, r in local.repo_raw : "repos/${p}.yaml: must be a mapping of keys" if r != null && !can(keys(r))],
    [for n, o in local.overlay_raw : "overlays/${n}.yaml: must be a mapping of keys" if o != null && !can(keys(o))],
  )

  repos = {
    for p, r in local.repos_in : p => {
      name         = basename(p)
      folder       = dirname(p) == "." ? "" : dirname(p)
      depth        = length(split("/", p)) - 1
      source       = try(tostring(r.source), null)
      overlay      = try(r.overlay, null)
      dev_overlay  = try(r.dev_overlay, null)
      tag_overlays = try({ for t, o in r.tag_overlays : t => o if o != null }, {})
      bindings     = try([for n in r.bindings : tostring(n)], [])
      dev_bindings = try([for n in r.dev_bindings : tostring(n)], [])
      tag_bindings = try({ for t, ns in r.tag_bindings : t => [for n in ns : tostring(n)] if ns != null }, {})
    }
  }

  shape_errors = flatten([
    for p, r in local.repos_in : concat(
      [for k in keys(r) : "repos/${p}.yaml: unknown key ${k}" if !contains(local.repo_keys, k)],
      # Required even when it matches the file name: it can't be changed once
      # the repo exists, and renaming or moving a file mustn't change it.
      !contains(keys(r), "source") && can(keys(local.repo_raw[p])) ? ["repos/${p}.yaml: source is required"] : [],
      contains(keys(r), "source") && !can(tostring(r.source)) ? ["repos/${p}.yaml: source must be a catalog image name"] : [],
      [for k in ["bindings", "dev_bindings"] : "repos/${p}.yaml: ${k} must be a list of overlay names" if contains(keys(r), k) && !can([for n in r[k] : tostring(n)])],
      contains(keys(r), "tag_bindings") && !can({ for t, ns in r.tag_bindings : t => [for n in ns : tostring(n)] if ns != null }) ? ["repos/${p}.yaml: tag_bindings must map tags to lists of overlay names"] : [],
      [for k in ["overlay", "dev_overlay"] : "repos/${p}.yaml: ${k} must be a mapping" if contains(keys(r), k) && !can(keys(r[k]))],
      contains(keys(r), "tag_overlays") && !can(keys(r.tag_overlays)) ? ["repos/${p}.yaml: tag_overlays must map tags to overlays"] : [],
    )
  ])

  # Only these files are read, so anything else is probably a mistake, such
  # as a .yml extension or an overlay in a subdirectory.
  unexpected_files = concat(
    [for f in fileset(var.repos_dir, "**") : "repos/${f}: only .yaml files are read" if !endswith(f, ".yaml") && f != "schema.json" && !startswith(basename(f), ".")],
    [for f in fileset(var.overlays_dir, "**") : "overlays/${f}: only .yaml files directly in overlays/ are read" if(strcontains(f, "/") || !endswith(f, ".yaml")) && f != "schema.json" && !startswith(basename(f), ".")],
  )

  # YAML reads an unquoted number-like key such as 3.10 as a number, so it
  # arrives as "3.1" and would bind to the wrong tag. Checking the raw text is
  # the only way to see it.
  unquoted_keys = concat(
    flatten([for p, t in local.repo_text : [for m in regexall("(?m)^[ \\t]+([0-9][0-9._eE+-]*)[ \\t]*:", t) : "repos/${p}.yaml: quote the key ${m[0]}"]]),
    flatten([for n, t in local.overlay_text : [for m in regexall("(?m)^[ \\t]+([0-9][0-9._eE+-]*)[ \\t]*:", t) : "overlays/${n}.yaml: quote the key ${m[0]}"]]),
  )

  # Every folder a repo sits in, plus each of its parents.
  folder_paths = distinct(flatten([
    for r in values(local.repos) : r.folder == "" ? [] : [
      for i in range(1, length(split("/", r.folder)) + 1) : join("/", slice(split("/", r.folder), 0, i))
    ]
  ]))

  # Repo and folder names are OCI path components and overlay file names
  # follow the same rule. The overlay naming in modules/image-repo relies on
  # none of them containing a space or "..".
  name_errors = concat(
    [for p, r in local.repos : "repos/${p}.yaml: nested more than ${local.max_depth} folders deep" if r.depth > local.max_depth],
    [for p, r in local.repos : "repos/${p}.yaml: name must be lowercase letters and digits separated by single '.', '_' or '-'" if !can(regex(local.name_pattern, r.name))],
    [for f in local.folder_paths : "repos/${f}/: folder name must be lowercase letters and digits separated by single '.', '_' or '-'" if !can(regex(local.name_pattern, basename(f)))],
    [for n in keys(local.shared_in) : "overlays/${n}.yaml: name must be lowercase letters and digits separated by single '.', '_' or '-'" if !can(regex(local.name_pattern, n))],
    [for f in local.folder_paths : "repos/${f}/: folder already exists outside this configuration (var.reserved_folders)" if !strcontains(f, "/") && contains(var.reserved_folders, f)],
    flatten([
      for p, r in local.repos : [
        for t in distinct(concat(keys(r.tag_overlays), keys(r.tag_bindings))) : "repos/${p}.yaml: ${t} isn't a valid tag" if !can(regex(local.tag_pattern, t))
      ]
    ]),
    [for p, r in local.repos : "repos/${p}.yaml: tag_overlays has tags differing only by case, which overlay names can't tell apart" if length(distinct([for t in keys(r.tag_overlays) : lower(t)])) != length(r.tag_overlays)],
  )

  # Shared overlays each repo binds, keyed by overlay name. An overlay can be
  # bound to a given repo only once, which also makes the name a stable key.
  binding_entries = {
    for p, r in local.repos : p => concat(
      [for n in r.bindings : { name = n, kind = "ALL", tag = null }],
      [for n in r.dev_bindings : { name = n, kind = "VARIANT", tag = null }],
      flatten([for t, ns in r.tag_bindings : [for n in ns : { name = n, kind = "EXACT", tag = t }]]),
    )
  }
  binding_errors = flatten([
    for p, es in local.binding_entries : concat(
      [for e in es : "repos/${p}.yaml: no overlays/${e.name}.yaml to bind" if !contains(keys(local.shared_in), e.name)],
      [for n in distinct(es[*].name) : "repos/${p}.yaml: ${n} is bound more than once; an overlay can be bound to an image only once" if length([for e in es : e if e.name == n]) > 1],
    )
  ])
  bindings = {
    for p, es in local.binding_entries : p => {
      for n, group in { for e in es : e.name => e... } : n => { kind = group[0].kind, tag = group[0].tag }
      if contains(keys(local.shared_in), n)
    }
  }

  # Overlays bound with the same selector must merge commutatively: the API
  # rejects a binding that sets a key another sets to a different value, and
  # doesn't say which run_as wins. Values are compared as strings, since the
  # overlay type converts them, and named list entries are keyed by name.
  overlay_sources = merge(
    { for n, o in local.shared_in : "overlays/${n}.yaml" => o },
    merge([
      for p, r in local.repos : merge(
        { for k, v in { overlay = r.overlay, dev_overlay = r.dev_overlay } : "repos/${p}.yaml ${k}" => v if v != null },
        { for t, o in r.tag_overlays : "repos/${p}.yaml tag_overlays.${t}" => o },
      )
    ]...),
  )
  normalized = {
    for at, x in local.overlay_sources : at => {
      packages             = try([for v in x.contents.packages : tostring(v)], [])
      runtime_repositories = try([for v in x.contents.runtime_repositories : tostring(v)], [])
      run_as               = try(tostring(x.accounts.run_as), null)
      keyed = {
        environment                = try({ for k, v in x.environment : k => tostring(v) if v != null }, {})
        annotations                = try({ for k, v in x.annotations : k => tostring(v) if v != null }, {})
        "contents.runtime_keyring" = try({ for e in x.contents.runtime_keyring : tostring(e.name) => jsonencode({ for k, v in e : k => tostring(v) if v != null })... }, {})
        "accounts.users"           = try({ for e in x.accounts.users : tostring(e.username) => jsonencode({ for k, v in e : k => tostring(v) if v != null })... }, {})
        "accounts.groups"          = try({ for e in x.accounts.groups : tostring(e.groupname) => jsonencode({ for k, v in e : k => (can(tostring(v)) ? tostring(v) : jsonencode(v)) if v != null })... }, {})
        "certificates.additional"  = try({ for e in x.certificates.additional : tostring(e.name) => jsonencode({ for k, v in e : k => tostring(v) if v != null })... }, {})
      }
    }
  }
  members = {
    for p, r in local.repos : p => merge(
      {
        all = concat([for n, b in local.bindings[p] : "overlays/${n}.yaml" if b.kind == "ALL"], r.overlay == null ? [] : ["repos/${p}.yaml overlay"])
        dev = concat([for n, b in local.bindings[p] : "overlays/${n}.yaml" if b.kind == "VARIANT"], r.dev_overlay == null ? [] : ["repos/${p}.yaml dev_overlay"])
      },
      {
        for t in distinct(concat(keys(r.tag_overlays), keys(r.tag_bindings))) : "tag ${t}" => concat(
          [for n, b in local.bindings[p] : "overlays/${n}.yaml" if b.kind == "EXACT" && b.tag == t],
          contains(keys(r.tag_overlays), t) ? ["repos/${p}.yaml tag_overlays.${t}"] : [],
        )
      },
    )
  }
  conflicts = flatten([
    for p, sel in local.members : [
      for kind, m in sel : concat(
        flatten([
          for f in keys(local.normalized[m[0]].keyed) : [
            for key in distinct(flatten([for at in m : keys(local.normalized[at].keyed[f])])) :
            "repos/${p}.yaml ${kind}: ${f} ${key} differs between ${join(" and ", [for at in m : at if contains(keys(local.normalized[at].keyed[f]), key)])}"
            if length(distinct([for at in m : jsonencode(local.normalized[at].keyed[f][key]) if contains(keys(local.normalized[at].keyed[f]), key)])) > 1
          ]
        ]),
        length(distinct([for at in m : local.normalized[at].run_as if local.normalized[at].run_as != null])) > 1 ? [
          "repos/${p}.yaml ${kind}: accounts.run_as differs between ${join(" and ", [for at in m : at if local.normalized[at].run_as != null])}"
        ] : [],
      ) if length(m) > 1
    ]
  ])

  # What each repo's images get from their bound overlays, per selector:
  # all tags, -dev tags, and each tag with its own overlays, which layer on
  # top of the first two.
  effective = {
    for p, sel in local.members : p => {
      for kind, m in sel : kind => {
        packages             = distinct(flatten([for at in m : local.normalized[at].packages]))
        runtime_repositories = distinct(flatten([for at in m : local.normalized[at].runtime_repositories]))
        environment          = merge([for at in m : local.normalized[at].keyed.environment]...)
        annotations          = merge([for at in m : local.normalized[at].keyed.annotations]...)
        certificates         = distinct(flatten([for at in m : keys(local.normalized[at].keyed["certificates.additional"])]))
        run_as               = try([for at in m : local.normalized[at].run_as if local.normalized[at].run_as != null][0], null)
        from                 = m
      } if length(m) > 0
    }
  }
}
