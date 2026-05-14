#!/usr/bin/env bash
# codex-review-gate.sh — PreToolUse hook on Bash
#
# Blocks `git commit` when no Codex review artifact exists for the current
# staged diff, with vibe/* and spike/* branches exempted.
#
# Triggered by: Claude Code PreToolUse on Bash, registered in
#   ~/.claude/settings.json (see settings.json.example).
#
# Hook input (from Claude Code via stdin, JSON):
#   { "tool_input": { "command": "git commit -m ..." }, ... }
#
# Hook exit codes:
#   0 → allow tool to run
#   2 → block (Claude sees the stderr message)
#
# Artifact format: ~/.claude/review-artifacts/<diff-hash>.json
#   { "verdict": "GO" | "WAIVER:<reason>",
#     "diff_hash": "<sha256>",
#     "reviewed_at": "<ISO ts>",
#     "branch": "<name>" }

set -euo pipefail

ARTIFACT_DIR="$HOME/.claude/review-artifacts"
INPUT="$(cat)"

# --- Resolve hash command (Linux: sha256sum; macOS: shasum -a 256) ---
HASH_CMD=""
if command -v sha256sum >/dev/null 2>&1; then
  HASH_CMD="sha256sum"
elif command -v shasum >/dev/null 2>&1; then
  HASH_CMD="shasum -a 256"
else
  echo "codex-review-gate: WARN no sha256sum/shasum found, hook fails open" >&2
  exit 0
fi

# --- Extract command from PreToolUse stdin payload ---
CMD=""
if command -v jq >/dev/null 2>&1; then
  CMD=$(echo "$INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null || echo "")
fi
if [[ -z "$CMD" ]]; then
  CMD=$(echo "$INPUT" | grep -oE '"command"[[:space:]]*:[[:space:]]*"[^"]*"' | head -1 | sed -E 's/.*"command"[[:space:]]*:[[:space:]]*"([^"]*)".*/\1/')
fi

# --- Detect git commit anywhere in the command (incl. `cd repo && git commit`, `git -C path commit`) ---
if ! echo "$CMD" | grep -qE '(^|[[:space:]&;|]+)git([[:space:]]+(-C[[:space:]]+[^[:space:]]+|--git-dir[[:space:]]*=*[^[:space:]]+|--work-tree[[:space:]]*=*[^[:space:]]+))*[[:space:]]+commit\b'; then
  exit 0
fi

# --- Resolve which repo we're committing in ---
REPO_DIR=$(pwd)

if [[ "$CMD" =~ git[[:space:]]+-C[[:space:]]+\"?([^\"\;\|\&[:space:]]+)\"? ]]; then
  CD_TARGET="${BASH_REMATCH[1]}"
  [[ -d "$CD_TARGET" ]] && REPO_DIR="$CD_TARGET"
elif [[ "$CMD" =~ cd[[:space:]]+\"?([^\"\;\|\&[:space:]]+)\"?[[:space:]]*\&\& ]]; then
  CD_TARGET="${BASH_REMATCH[1]}"
  [[ -d "$CD_TARGET" ]] && REPO_DIR="$CD_TARGET"
fi

cd "$REPO_DIR" 2>/dev/null || exit 0

# --- Get current branch ---
BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")
if [[ -z "$BRANCH" ]]; then
  exit 0
fi

# --- vibe/* and spike/* branches: exempt by design ---
if [[ "$BRANCH" =~ ^(vibe|spike)/ ]]; then
  exit 0
fi

# --- Compute hash of staged diff ---
# IMPORTANT: pipe directly. Don't capture diff into a variable then `echo -n "$var"`
# — command substitution strips trailing newlines and the hash will mismatch the
# manual-write recipe shown in the BLOCKED message and codex-review-guide.md.
DIFF_HASH=$(git diff --cached 2>/dev/null | $HASH_CMD | cut -d' ' -f1)
EMPTY_HASH=$(printf '' | $HASH_CMD | cut -d' ' -f1)
if [[ -z "$DIFF_HASH" || "$DIFF_HASH" == "$EMPTY_HASH" ]]; then
  exit 0
fi

ARTIFACT_FILE="$ARTIFACT_DIR/$DIFF_HASH.json"

if [[ -f "$ARTIFACT_FILE" ]]; then
  VERDICT=$(grep -oE '"verdict"[[:space:]]*:[[:space:]]*"[^"]+"' "$ARTIFACT_FILE" 2>/dev/null | head -1 | sed -E 's/.*"verdict"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/')
  # Strict: exactly "GO", or "WAIVER:<non-empty reason>"
  if [[ "$VERDICT" == "GO" || "$VERDICT" =~ ^WAIVER:.+$ ]]; then
    exit 0
  fi
fi

# --- Block with helpful guidance ---
ISO_NOW=$(date -u +"%Y-%m-%dT%H:%M:%SZ" 2>/dev/null || date)
cat >&2 <<EOF
=== codex-review-gate: BLOCKED ===

branch:    $BRANCH
diff_hash: $DIFF_HASH
expected:  $ARTIFACT_FILE

No Codex review artifact found for the staged diff.

Resolutions:
  1) Run a Codex review on the diff. On verdict=GO, write the artifact:
     mkdir -p "$ARTIFACT_DIR"
     cat > "$ARTIFACT_FILE" <<JSON
     {"verdict":"GO","diff_hash":"$DIFF_HASH","reviewed_at":"$ISO_NOW","branch":"$BRANCH"}
JSON

  2) Explicit WAIVER (your call, your record — reason required):
     cat > "$ARTIFACT_FILE" <<JSON
     {"verdict":"WAIVER:single-typo-fix","diff_hash":"$DIFF_HASH","reviewed_at":"$ISO_NOW","branch":"$BRANCH"}
JSON

vibe/* and spike/* branches are exempted — switch branch if this is vibe work.
EOF
exit 2
