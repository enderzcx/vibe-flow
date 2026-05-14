# Codex Review Pathways + Artifact Protocol

This is a reference for how to do Codex-side adversarial reviews and produce the artifact that `~/.claude/hooks/codex-review-gate.sh` expects.

## Three pathways (don't mix)

| Target | Method | Anti-pattern |
|---|---|---|
| **Local git diff / code change** | `/codex:review` slash command (if you have the codex plugin) — reviews `git diff --cached` directly | Don't paste diff via stdin |
| **Document / doctrine / plan / design markdown** (no git repo, or not a code change) | `cat <file> \| codex exec --skip-git-repo-check "<prompt>"` | `/codex:review` ignores docs not in git |
| **Multi-turn conversational review** | Whatever conversational pane your setup provides (e.g., a side panel where Codex runs interactively) | One-shot slash command for a multi-turn discussion is high-overhead |

## Pathway A — document / doctrine / plan review

Template:

```bash
cat <doc path> | codex exec --skip-git-repo-check "<review prompt>"
```

Why this shape:

- `/codex:review` only sees `git diff`; for `~/.claude/memory/*.md` style docs it returns nothing
- `--skip-git-repo-check` bypasses the "must be in a git repo" guard
- stdin pipe ships the whole document into codex's `<stdin>` block

Practical tips:

1. **Lengthen timeout**: in your tool runner, allow ~300000ms
2. **Output is large**: extract the final JSON with `tail -c 20000` if needed
3. **Demand structured output**: prompt explicitly with "output JSON only, no preamble"
4. **Tell codex not to be anchored**: write "do not be biased by any prior review notes; judge independently"
5. **Ignore MCP auth ERROR lines**: codex sometimes prints them on startup, doesn't affect the review itself

Example:

```bash
cat ~/.claude/memory/your-doctrine.md | \
  codex exec --skip-git-repo-check "You are a senior agent architect. Independently review this doctrine (passed via stdin)...

Output strict JSON, no preamble:
{
  \"verdict\": \"PASS|FIX|BLOCKED\",
  \"agreed_with_author\": [...],
  ...
}"
```

## Pathway B — code review (with git diff)

- If you have a `/codex:review` slash command (e.g. via the codex plugin): run it on the staged diff
- If not: use `git diff --cached | codex exec` directly with a code-review prompt
- **Don't use** `cat | codex exec` for reviewing actual code changes — that's the doc pathway

## Pathway C — conversational / multi-turn review

- Use whatever side-panel/conversational interface your setup provides
- High startup cost; use only when the back-and-forth genuinely needs multiple turns

## Decision tree

1. In git repo **and** code change → **B**
2. Markdown / doc / plan / design → **A**
3. Need multi-turn discussion → **C**
4. Otherwise → default **A**

---

## Review Artifact (paired with codex-review-gate hook)

**Required**: when pathway B yields verdict=GO, write an artifact to `~/.claude/review-artifacts/<diff-hash>.json`.

`~/.claude/hooks/codex-review-gate.sh` runs as a Claude Code PreToolUse hook on Bash, intercepts `git commit`, checks the artifact exists with verdict ∈ {`GO`, `WAIVER:<reason>`}. **No artifact = blocked**.

`vibe/*` and `spike/*` branches are exempted by default.

### Artifact format

```json
{
  "verdict": "GO",
  "diff_hash": "<sha256 of git diff --cached>",
  "reviewed_at": "<ISO 8601 timestamp>",
  "branch": "<git branch name>"
}
```

### After review GO — write the artifact

```bash
# Linux / Git-Bash
DIFF_HASH=$(git diff --cached | sha256sum | cut -d' ' -f1)
# macOS
# DIFF_HASH=$(git diff --cached | shasum -a 256 | cut -d' ' -f1)

BRANCH=$(git rev-parse --abbrev-ref HEAD)
ISO_NOW=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
mkdir -p "$HOME/.claude/review-artifacts"
cat > "$HOME/.claude/review-artifacts/$DIFF_HASH.json" <<JSON
{"verdict":"GO","diff_hash":"$DIFF_HASH","reviewed_at":"$ISO_NOW","branch":"$BRANCH"}
JSON
```

### WAIVER (skip review with explicit reason)

The reason is required and non-empty. Examples: `"single typo fix"`, `"follow-up to reviewed PR"`, `"rollback only"`.

```bash
cat > "$HOME/.claude/review-artifacts/$DIFF_HASH.json" <<JSON
{"verdict":"WAIVER:single-typo-fix","diff_hash":"$DIFF_HASH","reviewed_at":"$ISO_NOW","branch":"$BRANCH"}
JSON
```

WAIVER is always available — but writing a reason gives you a moment to question whether it's worth the skip.

### Caveats

- The artifact is bound to the staged diff hash. Stage another change → hash changes → artifact no longer applies → re-review.
- Switching branches doesn't invalidate the artifact (hash is content-based).
- Artifacts are not auto-pruned. Periodically clean `~/.claude/review-artifacts/` for old hashes.
