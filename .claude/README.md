# .claude — portable Claude Code config

This directory supplies shared instructions, skills and hooks for Claude Code.
`install.sh` links them into `~/.claude/` and seeds user settings on first install.

## Why not just symlink all of `~/.claude`?

Because most of `~/.claude` is **not** config — it's runtime state Claude
Code writes as you work, and none of it belongs in git:

| tracked here (portable) | left in `~/.claude`, never tracked |
|---|---|
| `CLAUDE.md` — global defaults | `projects/` — session transcripts (tens of MB) |
| `agents/` — the curated subagents | `.credentials.json` — OAuth tokens |
| `settings.template.json` — portable defaults | `settings.json` — active model, permissions, plugins and integration settings |
| `skills/` — portable skills (custom slash commands live here too) | `plugins/` — cloned plugin repos (reinstall) |
| `rules/` — path-scoped reference sheets (Go, Lua, shell…); load only with matching files | `*-cache/`, `file-history/`, `history.jsonl`, `sessions/`, `daemon*`, `jobs/`, `tasks/` |
| `hooks/` — scripts `settings.json`'s hooks run (tmux guard, pane recorder) |  |

So `~/.claude` itself stays a real directory; only the portable files are
symlinks back into this repo. The `.gitignore` here is a belt-and-suspenders
blocklist so none of that runtime state can slip in even by accident.

`~/.claude/settings.json` belongs to the machine. On a fresh install it starts
with the [settings template](settings.template.json). Existing regular files
and links managed elsewhere are preserved. The installer converts its own
former settings symlink into a regular file, using the old target's contents
if present, or the template if the target is gone.

## What gets linked (see `../install.sh`)

```
~/.claude/CLAUDE.md      -> .claude/CLAUDE.md      # loaded every session
~/.claude/agents/*       -> .claude/agents/*       # per-entry (link_children)
~/.claude/skills/*       -> .claude/skills/*       # per-entry (link_children)
~/.claude/rules/*        -> .claude/rules/*        # per-entry; each has `paths:` frontmatter
~/.claude/hooks/*        -> .claude/hooks/*        # per-entry
```

## What the hooks in `settings.json` do

The [settings template](settings.template.json) enables the following hooks.

- **tmux badge** (`~/.config/tmux/tmux-agent-state`): `UserPromptSubmit` clears,
  `Stop` marks background work done. Permission requests, failures and
  elicitation dialogs send a toast and flag a pane that needs attention
  when it is out of focus. `SessionEnd` clears the badge.
  If an older setup sends two toasts per prompt, keep the `PermissionRequest`
  hook and remove `permission_prompt` from the `Notification` matcher for
  `tmux-agent-state`. Leave any other notification handlers alone.
- **resume after reboot**: `SessionStart` stores the session id as the tmux
  pane option `@claude_session`; `tmux-snapshot` records it and a restore
  types `claude -r <id>` into the pane, unsent.
- **session names** (`hooks/session-title.sh`, `SessionStart`): `<repo>@<branch>`
  unless already named, so `claude -r dotfiles@main` works and `C-a a` lists
  something readable. `terminalTitleFromRename: false` keeps the pane border
  on Claude's live task title.
- **tmux guard** (`hooks/tmux-guard.sh`, `PreToolUse` on Bash): denies
  `new-session`/`new-window`/`split-window` without `-d`, `capture-pane`
  without `-p`, and `send-keys` into any pane this session did not create.
  `hooks/tmux-record-pane.sh` (`PostToolUse`) is how it knows which panes
  those are. Use plain fields such as `#{pane_id}` in read commands.
  The guard rejects literal shell jobs in tmux read formats.
- **Destructive commands** (`hooks/destructive-guard.sh`, `PreToolUse` on Bash)
  ask for approval before common operations such as `git reset --hard`.
  Both guards check command text. Shell wrappers and alternative spellings
  can evade these checks.
- **Lint on edit** (`hooks/lint-on-edit.sh`, `PostToolUse`) reports issues
  in the edited file when the matching linter is installed.

`hooks/artifact-reindex.sh` is optional. Only machines with the matching
local index should register it for `PostToolUse` on `Artifact`.

## Bootstrapping a fresh machine

```sh
git clone https://github.com/notjrbauer/dotfiles.git && cd dotfiles
./install.sh          # link shared files and seed missing user settings
claude auth login     # one-time auth with Claude Code installed
```

Choose the model and plugins in Claude on that machine. Private marketplace
names and service endpoints belong in the local user settings. To enable
Claude session reporting in Herdr, run `herdr integration install claude`.

## Adding more portable config later

Add a personal agent, rule, skill or hook to its existing directory and run
`./install.sh` from the repo root. The installer links each entry automatically.
A new top-level managed file needs its own link in the installer. For a custom
slash command, use `skills/<name>/SKILL.md`. The [agent and skill guide](agents/README.md)
explains how to choose between a personal skill and a project-scoped one.
