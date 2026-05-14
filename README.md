# claude-skills

A vibe-friendly + structured-engineering workflow for Claude Code. Routes any task into the right path (vibe lane / new project / structured task) and gates `git commit` on Codex review artifacts.

## What this gives you

- **Single workflow entry** — `/vibe-flow` skill auto-routes "I want to do X" to the right path
- **Vibe lane** — explore/spike with cost guardrail + signal observation, no Gravity ceremony
- **5-field echo-back** — prevents misunderstood requests on non-trivial tasks
- **Commit gate** — `git commit` blocked on main/feature branches unless a Codex review artifact exists; `vibe/*` and `spike/*` branches auto-exempted
- **5 belief-layer rules in CLAUDE.md** — Environment Awareness, Definition of Done, Source Fidelity, Plan-doc Half-Life, Multi-Session Handoff

## Prerequisites

- Claude Code installed
- `bash` + `git` available in your shell
- One of: `sha256sum` (Linux / Git-Bash on Windows) **or** `shasum` (macOS) — the hook auto-detects
- Optional: `jq` for cleaner hook stdin parsing (falls back to `grep` + `sed` if absent)

## Optional integrations referenced (NOT bundled here)

The CLAUDE.md and skills mention these — **if you don't use them, just delete those references**:

- `/codex:review` slash command — provides Codex-side adversarial review (e.g., the `codex` plugin); the hook merely checks for an artifact, you can produce the artifact however you want
- `/think` / `/triad` — workflow skills; replaceable with your own planning tools
- `engineering-playbook.md` — your team's playbook reference; replace with whatever doc you actually use
- A "Vibe Factory" doctrine document — referenced in CLAUDE.md for cost guardrails / signal observation philosophy; the SKILL files contain enough self-contained rules to use without it

## Install

```bash
git clone https://github.com/enderzcx/vibe-flow.git
cd vibe-flow

# 1) Make sure target dirs exist
mkdir -p ~/.claude/skills ~/.claude/hooks ~/.claude/memory ~/.claude/review-artifacts

# 2) Copy CLAUDE.md.example → ~/.claude/CLAUDE.md, then edit placeholders
cp CLAUDE.md.example ~/.claude/CLAUDE.md
#    Replace <YOUR_PATH_TO>, <YOUR_NAME>, etc. before saving
#    If you don't have an engineering-playbook, just delete those lines

# 3) Copy skills (vibe-default + task-echo-back are ready-to-use; vibe-flow is .example)
cp -r skills/vibe-default ~/.claude/skills/
cp -r skills/task-echo-back ~/.claude/skills/
cp -r skills/vibe-flow ~/.claude/skills/
mv ~/.claude/skills/vibe-flow/SKILL.md.example ~/.claude/skills/vibe-flow/SKILL.md
#    Optionally edit ~/.claude/skills/vibe-flow/SKILL.md (placeholders, trigger words)

# 4) Install hook
cp hooks/codex-review-gate.sh ~/.claude/hooks/
chmod +x ~/.claude/hooks/codex-review-gate.sh

# 5) Register hook in settings.json (NEVER overwrite an existing one)
if [ ! -f ~/.claude/settings.json ]; then
  cp settings.json.example ~/.claude/settings.json
  echo "settings.json created from example"
else
  echo "WARN: ~/.claude/settings.json already exists. Open it and merge the 'hooks'"
  echo "block from settings.json.example manually. Do NOT overwrite — you'll lose"
  echo "your existing config (theme, plugins, env, etc.)."
fi

# 6) Optional: install Codex review pathways guide
cp memory/codex-review-guide.md ~/.claude/memory/
```

## Smoke test (verify install)

In any throwaway repo:

```bash
mkdir -p /tmp/hook-smoke && cd /tmp/hook-smoke
git init -q
echo "test" > a.txt
git add a.txt
git -c user.email=t@t.t -c user.name=t commit -q -m init

# Test 1: feature branch + no artifact → SHOULD BLOCK (exit 2)
git checkout -q -b feature/test
echo "change" >> a.txt && git add a.txt
echo '{"tool_input":{"command":"git commit -m test"}}' | bash ~/.claude/hooks/codex-review-gate.sh
echo "feature exit: $?"   # expect 2

# Test 2: vibe branch → SHOULD PASS (exit 0)
git checkout -q -b vibe/test
echo '{"tool_input":{"command":"git commit -m test"}}' | bash ~/.claude/hooks/codex-review-gate.sh
echo "vibe exit: $?"      # expect 0

cd / && rm -rf /tmp/hook-smoke
```

If both expected exit codes match, install is correct.

## How it works

### Trigger words (auto-route to /vibe-flow)

| You say | Routes to |
|---|---|
| `explore X` / `spike X` / `vibe X` / `先验证` / `试一下` | Vibe lane (skip Gravity, red-line check, 7-step flow) |
| `想做新项目` / `起个项目` / `想做 X` | New project 4-question (探索 / 知架构 / 有客户) |
| `改 X` / `修 Y` / `做下 Z`（>5 lines / cross-file / prod） | 5-field echo-back |
| `改个 typo` | Direct execution (trivial) |

### Commit gate

Hook runs on `git commit` via Claude Code's PreToolUse:

- `vibe/*`, `spike/*` branches → auto-pass
- Other branches → must have artifact at `~/.claude/review-artifacts/<diff-hash>.json` with `verdict: "GO"` or `WAIVER:<reason>` (reason required, non-empty)
- The hook does NOT generate the artifact itself; you (or your `/codex:review` skill, if you have one) write it
- Manual artifact write — see hook output when blocked, copy-paste-ready

### The 4 always-on rules

Regardless of which path you take, these enforce throughout:

1. **Environment Awareness** — answer "local/dev/prod? stale procs? reversible?" before any action
2. **Definition of Done** — concrete evidence (screenshot/curl/test output) before saying "done"; `git push ≠ deployed`
3. **Source Fidelity** — primary source citations for factual claims; `[UNVERIFIED]` if not
4. **Plan-doc Half-Life** — every plan declares `half_life: 24h | 7d | 30d | permanent`

## File map

```
.
├── CLAUDE.md.example              # Belief-layer rules; copy + customize
├── skills/
│   ├── vibe-flow/SKILL.md.example # Single workflow entry; copy + rename + customize
│   ├── vibe-default/SKILL.md      # Vibe lane direct entry (ready-to-use)
│   └── task-echo-back/SKILL.md    # 5-field echo direct entry (ready-to-use)
├── hooks/
│   └── codex-review-gate.sh       # PreToolUse Bash hook on git commit
├── memory/
│   └── codex-review-guide.md      # Codex review pathways + artifact protocol
├── settings.json.example          # Hook registration block (merge into your settings.json)
├── .gitignore.example             # Suggested patterns; rename to .gitignore in your local config repo
└── README.md
```

## Customize

- **Replace placeholders** in `~/.claude/CLAUDE.md` (after copy):
  - `<YOUR_NAME>` → your name
  - `<YOUR_PATH_TO>` → your engineering playbook / Vibe Factory location (or delete those lines)
- **Tune cost guardrails** in `~/.claude/skills/vibe-default/SKILL.md` (default: 4h / $2 / 50 API calls)
- **Adjust trigger words** in skill `description:` frontmatter to match your language preference
- **Edit hook branch exemptions** in `~/.claude/hooks/codex-review-gate.sh` (default: `vibe/*`, `spike/*`)

## Caveats

- **Multi-Session Handoff** in CLAUDE.md is advisory — no hook enforcement, relies on discipline.
- **Plan-doc auto-archive** is not implemented — relies on manual archiving.
- **Hook fails open** (exit 0) if neither `sha256sum` nor `shasum` is available, so install isn't bricked on minimal systems.
- **Hook command parsing** detects `git commit`, `git -C path commit`, and `cd path && git commit` patterns. Other exotic invocations (e.g., piped/eval'd) may slip through.

## Background

This config emerged from analyzing 30 days of Claude Code usage where 5 friction patterns dominated:

- Wrong Approach (33 events) — jumping in before understanding intent
- Buggy Code (30 events) — declaring done without verification
- Misunderstood Request (28 events) — env/identity/source confusion

The skills + hook + CLAUDE.md additions structurally enforce roughly 70% of these by making the right behavior the default.

## License

MIT — fork, customize, share back if you find it useful.
