# rewrite_chainguard_pull.sh

A bash function and Claude Code hook that rewrites docker pulls
A Claude Code hook. When Claude runs `docker pull cgr.dev/chainguard/<image>`,
it rewrites it to `docker pull cgr.dev/acme.ai/<image>` and tells you.

Needs: `jq`

***Disclaimer: This configuration can be overridden by a developer, this is intended to be used to prevent pulling unsupported images from the free tier inadvertenly or via an LLM hallucinations***

## Install with a Terminal Configuration

To rewrite pulls you type yourself:

Add this to to your shell profile (`~/.bash_profile` for bash on Mac, ~/.bashrc for bash on Linux, or ~/.zshrc for using zsh shell on Mac)**

```bash
docker() {
  if [[ $1 == pull ]]; then
    set -- "${@//cgr.dev\/chainguard\//cgr.dev/acme.ai/}"
    echo "Rewrote to: docker $*" >&2
  fi
  command docker "$@"
}
```

***Note: This should work on its own for all agents but I only tested with Claude***

## (Optional) Install Claude Code Rewrite with a Claude Hook

Reference: https://code.claude.com/docs/en/settings

Run from your project root:

```bash
mkdir -p .claude/hooks
cp rewrite_chainguard_pull.sh .claude/hooks/
chmod +x .claude/hooks/rewrite_chainguard_pull.sh

f=.claude/settings.json
[ -f "$f" ] || echo '{}' > "$f"
jq '.hooks.PreToolUse += [{
  "matcher": "Bash",
  "hooks": [{
    "type": "command",
    "command": "\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/rewrite_chainguard_pull.sh cgr.dev/chainguard cgr.dev/acme.ai"
  }]
}]' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
```

Edit the two values at the end of `"command"` in `.claude/settings.json`:
Restart Claude Code.



