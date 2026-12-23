# agents-scaffold

A portable working system for long-horizon **agentic development** —
distilled to the parts that aren't project-specific. Drop it into any
repo and an AI coding agent (or a human) knows how to work there:
autonomous small commits, a decision log, a session journal, a
human-decision queue, and git hooks that keep all three honest.

## What it installs

```
README.md                              # what the project IS (vision/overview)
AGENTS.md                              # how we work here (the centerpiece)
CLAUDE.md                              # imports AGENTS.md for Claude Code
docs/decisions.md                      # append-only ADR log — the "why"
project/journal/                       # per-session history (append-only)
project/brainstorms/                   # discovery captures
project/human-in-the-loop/QUEUE.md     # design forks only a human can rule on
.claude/rules/commit-message-style.md  # commit style (no AI attribution)
.githooks/
  pre-commit    # runs the fast verify gate
  commit-msg    # blocks AI attribution (Co-Authored-By for AI, banners)
  pre-push      # re-runs the full verify — nothing red leaves the machine
  lib-verify.sh # resolves a verify target: scripts/verify | npm | make
```

## Usage

```sh
# from the repo you want to set up:
/path/to/dotfiles/agents-scaffold/install.sh

# or point it at another repo:
/path/to/dotfiles/agents-scaffold/install.sh ~/code/my-project
```

The installer:

- skips existing template files and directories reached through symlinks,
- backs up replaced hooks in `.githooks/` as `<name>.bak.<timestamp>`,
- sets `core.hooksPath` to `.githooks` for this repo. If Git already points
  elsewhere or `.githooks` is a symlink, it skips hook setup entirely.

Then edit `AGENTS.md` to name the project and prune anything that
doesn't apply.

## The verify gate

The hooks look for a verify target in this order and run the first hit:
`scripts/verify` (executable) → npm `"verify"` script → Makefile
`verify:` target. If none exists yet the gate is skipped with a notice.
A broken `scripts/verify` link or an unreadable npm configuration that
mentions `"verify"` stops the gate. Keep verify **fast** (typecheck + tests +
build); `pre-push` runs it with `VERIFY_FULL=1` for a fuller lane your
script can branch on.

## Escape hatches

- `git config --unset core.hooksPath` — fully detach the hooks.
