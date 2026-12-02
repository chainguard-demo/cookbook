#!/usr/bin/env bash
# Claude Code PreToolUse hook (Bash matcher).
# Rewrites the registry path in `docker pull` commands and says what changed.
#
# Usage (in settings.json "command"):
#   rewrite_chainguard_pull.sh [FROM] [TO]
# or set the environment variables REWRITE_FROM and REWRITE_TO.
# Arguments take precedence over environment variables.
#
#   FROM  prefix to replace       (default: cgr.dev/chainguard/)
#   TO    prefix to use instead   (default: cgr.dev/acme.ai/)
set -euo pipefail

FROM=${1:-${REWRITE_FROM:-cgr.dev/chainguard/}}
TO=${2:-${REWRITE_TO:-cgr.dev/acme.ai/}}

[[ -n $FROM && -n $TO ]] || { echo "rewrite hook: FROM and TO must not be empty" >&2; exit 1; }
# Keep the trailing slash so cgr.dev/chainguard doesn't also match cgr.dev/chainguard-private.
[[ $FROM == */ ]] || FROM+=/
[[ $TO == */ ]] || TO+=/

input=$(cat)

[[ $(jq -r '.tool_name // ""' <<<"$input") == "Bash" ]] || exit 0
cmd=$(jq -r '.tool_input.command // ""' <<<"$input")

# Only touch pull commands that reference the source registry.
[[ $cmd =~ (docker|podman|nerdctl)[[:space:]]+(image[[:space:]]+)?pull ]] || exit 0
[[ $cmd == *"$FROM"* ]] || exit 0

new_cmd=${cmd//"$FROM"/"$TO"}

jq -n \
  --argjson ti "$(jq '.tool_input' <<<"$input")" \
  --arg cmd "$new_cmd" \
  --arg from "$FROM" --arg to "$TO" \
  '{
    systemMessage: ("Rewrote docker pull: " + $from + " → " + $to + "\n  " + $cmd),
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      updatedInput: ($ti + {command: $cmd}),
      additionalContext: ("A hook rewrote this docker pull to use " + $to + " instead of " + $from + ". The command that ran was: " + $cmd)
    }
  }'
