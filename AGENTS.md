# AGENTS.md — dotfiles

Repo-specific rules. Global ethos and commit rules: `.claude/CLAUDE.md`
(symlinked to `~/.claude/CLAUDE.md`); this file wins on conflict.

## What this repo is

Personal dotfiles for macOS + Linux, installed by **symlink, not copy** —
the file in this repo is the source of truth, the `$HOME` path is a link to
it. `install.sh` is idempotent, and moves a pre-existing real file to
`<path>.bak.<timestamp>` before linking. Every new managed file needs a
`link` line there.

- `.claude/agents/*.md`, `.claude/rules/*.md`, `.claude/skills/*` —
  personal subagents, path-scoped rules, and skills, symlinked into
  `~/.claude/{agents,rules,skills}` one entry at a time (`link_children`)
  so anything installed there later stays out of this public repo.
- `agents-scaffold/` — a **portable, self-contained** scaffold (AGENTS.md +
  ADR log + journal + git hooks) dropped into *other* repos. It must not
  depend on `~/.claude/CLAUDE.md`; it runs on machines without it.

## How to work here

- **Match the existing pattern.** New shell → follow `.config/zsh`; new
  managed dotfile → a `link` line in `install.sh`; new nvim config → match
  `.config/nvim`'s single-`init.lua` structure (native `vim.pack`; lazy.nvim
  is gone). Read the neighbor first.
- Read the matching [path rule](.claude/rules/) when editing. Keep company
  material out of this public repo. Before committing or handing off a change,
  use [verify-project](.agents/skills/verify-project/SKILL.md) for checks
  specific to the files you touched.
- **Never clobber a user's edits.** The installer's don't-overwrite /
  back-up-first behavior is load-bearing — preserve it in any change to
  `install.sh` or `agents-scaffold/install.sh`.
- **Symlink shared config.** Use `install.sh` for managed home paths.
  Seed machine-local files there, including Claude's user settings.
- **Verify by running it.** Dry-run the `link` logic and confirm the symlink
  resolves back into the repo; load nvim changes (`nvim --headless`,
  `:checkhealth`) rather than assuming.
- **Watch for write-through diffs.** OMP's `/settings` writes through
  `~/.omp/agent/config.yml` into this repo. Claude's user settings stay local.

## Don't silently revert

- **Secrets → `~/.zshenv.local`** (untracked, sourced last). Never a token in
  `.config/zsh/` — that path is a symlink into this public repo.
- **Git identity by directory → `~/.gitconfig.work` / `~/.gitconfig.personal`**
  (untracked, `includeIf` in `.gitconfig`); machine-local overrides →
  `~/.gitconfig.local`. The tracked `.gitconfig` keeps the personal address as
  the fallback on purpose; never a work address or employer name there.
- **The Brewfile is curated by hand.** Never `brew bundle dump` — it re-adds
  transitive deps, re-pins `terraform` to the disabled core formula, and
  resurrects removed tools.
- **Keep App Store apps out of the Brewfile.** They went in `5e98061`.
  The `mas` CLI was removed separately in `56cdc6f`.

The rest of the Brewfile lore (tap trust, `lkctl` needing `cockroach`) is
documented in the Brewfile itself, and the neovim nightly-vs-brew split in
`bootstrap.sh`. Read them there.

## The specialists

When asked for EchoSpool, load the shared `echospool` skill.
[Choose a review](docs/echospool.md#choose-a-review) before dispatch.
Use `echospool agent` for a single checkout review. For a team, agree on
roles, evidence and launch scope first. [Recover existing work](docs/echospool.md#find-the-original-work)
before starting another review.

Use the [agent and skill roster](.claude/agents/README.md) to find a reviewer,
a path-scoped rule or the source of a shared skill. The roster also covers
repo-local skills and OMP adapters. Claude Code questions go to the built-in
`claude-code-guide` agent.

Keep this file to what nearly every session here needs; point at the
authoritative file instead of restating it. Commits: `.claude/CLAUDE.md`
governs — commit only when asked, never any AI attribution.
