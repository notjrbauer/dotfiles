# Claude Code agents, rules, and skills

What lives under `.claude/` and why each piece has the shape it does.
Everything here is version-controlled and symlinked into `~/.claude/` **one
entry at a time** (`link_children` in `install.sh`) — `agents/*`, `rules/*`,
`skills/*` and `hooks/*` — so anything installed there later stays on this machine instead
of landing in a public repo.

## Where to edit

| When you need to… | Source |
|---|---|
| Find where a dotfile belongs or test a change in this repo | [Repository conventions](../../AGENTS.md) cover placement and installation. [verify-project](../../.agents/skills/verify-project/SKILL.md) lists the checks for each kind of change. |
| Change a personal workflow shared across repos | [Personal skills](../skills/). OMP also reads `~/.claude/skills`. Selected skills, such as `file-artifacts`, have an additional link in `~/.agents/skills`. |
| Change a reviewer's instructions or OMP tool access | Edit the brief in this directory for review behavior. Edit the [OMP adapter](../../.omp/agent/agents/README.md) for OMP tools and model selection. |
| Request an EchoSpool review | [Choose a reviewer or a team](../../docs/echospool.md#choose-a-review). [Recover existing work](../../docs/echospool.md#find-the-original-work) with the original IDs. |

## Choosing a rule, skill or subagent

A **subagent** buys *isolation*: a separate context that does a bounded job
and hands back a result. That's worth paying for when the job must be
read-only, must not see the authoring session, or would flood the main
context with file dumps. Every subagent's description is injected into every
session to route on, so each one costs context on every turn whether or not
it's used.

Reference knowledge — idioms, sharp edges, what replaced what — is not that.
It wants to be *in* the main model's context while it edits a matching file,
and nowhere else. That is exactly a **rule with `paths:` frontmatter**: it
loads when Claude reads a file matching the glob, and costs nothing until
then (https://code.claude.com/docs/en/memory#path-specific-rules). The old
roster had nine "rockstar" agents whose bodies were reference sheets; those
are now six rules.

A **skill** is for knowledge that isn't tied to a file type. `user-invocable:
false` makes it model-loaded background (its description still routes);
`disable-model-invocation: true` makes it a `/command` that costs nothing
until typed (https://code.claude.com/docs/en/skills).

## Subagents (3)

| agent | job | shape |
|---|---|---|
| `code-archaeologist` | map an unfamiliar repo: entry points, data flow, what's safe to remove | read-only (`disallowedTools: Write, Edit`), `model: sonnet` |
| `code-reviewer` | security review of a diff or PR; reports, never edits | `tools: Read, Grep, Glob, Bash` — no `Agent`, so no write path by spawning |
| `idiomatic-code-reviewer` | idiom/style pass on Go, shell, TS, Python | `model: sonnet` |

The two reviewers are also exposed to OMP through native definitions in
[`.omp/agent/agents/`](../../.omp/agent/agents/README.md). Those definitions read
the procedures here and supply OMP model roles and tool names.

## Rules (6) — `.claude/rules/`

| rule | loads when a file matches |
|---|---|
| `go.md` | `**/*.go`, `**/go.mod` |
| `lua.md` | `**/*.lua`, `**/nvim/**` (Lua language + a Neovim API section) |
| `frontend.md` | `**/*.{ts,tsx,js,jsx,svelte,vue}` |
| `shell.md` | `**/*.sh`, `**/*.bash`, `**/*.zsh`, `**/.zsh*`, `**/.zprofile`, `**/.githooks/**`, `**/githooks/**`, `**/.config/tmux/**`, `**/.config/ghostty/backdrop`, `**/bin/**` |
| `docker.md` | `**/Dockerfile*`, `**/*.dockerfile`, `**/docker-compose*.y*ml`, `**/compose.y*ml` |
| `docs.md` | `docs/**`, `**/README.md`, `**/runbooks/**`, `**/adr/**` |

A rule **without** `paths:` is loaded at launch, every session — that's the
cost being removed, so every file here has one. Rules carry idioms,
anti-patterns, and macOS-vs-GNU divergences, not version pins: pins rot, so
each rule says to verify version-specific claims at the source instead.

## Skills — `.claude/skills/`

- `backend-design` — `user-invocable: false`. Endpoint/schema/datastore/
  queue/retry/idempotency/consensus/replication reference, model-loaded when
  a design decision of that shape comes up. Merges the old
  `backend-architect` and `distributed-systems-specialist`.
- `perf` — `disable-model-invocation: true`; run `/perf`. The
  profile → fix → re-measure discipline and its report format.
- `fresh-review`, `tmux-panes` — explicit review and terminal workflows.
- `review-billing-change` — focused domain checks on a local diff; a PR uses
  the installed `review-billing-pr` workflow for revision capture and delivery.
- `file-artifacts` — local source, portable data and a handoff across clients;
  hosted publication is optional. Also linked into `~/.agents/skills`.
- [lsp-debug](../skills/lsp-debug/SKILL.md) — find symbol references and inspect
  runtime values in Codex, Claude or OMP. Ask “Who calls this method?” or
  “Stop in the failing Go test and show me the retry count.”
- [writing-modes](../skills/writing-modes/SKILL.md) — ADHD-friendly replies,
  product explanations, source summaries and agent handoffs. One entry serves
  Claude, Codex and OMP. Eng and pstack supply prose cleanup.

The private billing skills live in a separate checkout. Run
`./install.sh --ai-workflow` to link the available skills and OMP reviewers.

The LiveKit SDK skills come from the installed Claude plugin. OMP reads its
skill directory, and Codex follows per-skill links in `~/.agents/skills/`
to that same version. The Codex and Claude catalogs show names such as
`livekit:building-livekit-agents`. OMP shows `building-livekit-agents`.
Run `./install.sh --ai-workflow` after a plugin install,
upgrade or removal to refresh those links. The installer preserves independent
skill directories and links managed by other tools.

## Sharing private skills

Keep private plugins outside this checkout. Link each reviewed skill directory
into `~/.local/share/private-skills/` and run `./install.sh --private-skills`.
For a plugin, keep its manifest beside `skills/` and use the full command
name for the link so Claude recognizes the alias.

```sh
mkdir -p ~/.local/share/private-skills
ln -s "$HOME/path/to/team/skills/example" ~/.local/share/private-skills/team:example
./install.sh --private-skills
```

Codex reads the links in `~/.agents/skills`. Claude and OMP read the ones in
`~/.claude/skills`. Remove a selection link and rerun the command to retire
it. Existing independent installs stay in place. The full install and
`--ai-workflow` also refresh these links.

For a larger team library, keep the pinned source, local adaptations and
catalog in the private source directory. Use a short catalog skill to find
specialist commands. Keep broad, destructive or publishing workflows manual
with `disable-model-invocation: true` and the corresponding Codex policy in
`agents/openai.yaml`. Check for an existing plugin or independent skill first.
Keep its name and local edits. Installing instructions grants no tool access.

## Writing in Claude, Codex and OMP

Everyday replies lead with the answer and keep related details together. Plain
English also applies to reader-facing documents. Claude and interactive OMP
read the [shared defaults](../CLAUDE.md). Codex reads the writing preferences
in your machine-local `~/.codex/AGENTS.md`. The audience or task selects the
more detailed [writing guidance](../skills/writing-modes/SKILL.md).

| Example request | What you get |
|---|---|
| “Where do we stand?” | What changed, what is still open, and who owns the next action if there is one. |
| “What should go in the release note?” | What readers can now do or expect. A staging result stays labeled as staging. |
| “What did we decide in these notes?” | Decisions, evidence and open questions, including any missing information. |
| “This runbook is too long. Tighten it.” | A shorter procedure that retains the commands, ordering, failure paths and checks. |
| “Leave a handoff for the next coding agent.” | The task, relevant files, constraints and a way to verify completion. Ask for EchoSpool explicitly to contact a peer. |

“Give me the full technical walkthrough” changes the depth for that answer.
“Use paragraphs for this chat” carries forward until you say “back to normal.”
“Unslop this PR description” selects the existing prose editor directly.
For a product rewrite or handoff, select the audience first and polish the
draft afterward. Eng-mode supplies `unslop` in OMP. Pstack supplies it in
Claude and Codex, along with `deslop` for cleaning up a code diff.

## Terminal views

Start `omp` in your usual project pane and type `/eng-mode <task>`. As Eng-mode
records work, OMP shows the active phase and upcoming tasks above the prompt.
Keep chatting in that pane. The checklist updates there across messages and
clears five seconds after all tasks finish. Short questions can have no checklist.
Use `/todo expand` to see all phases, `/todo collapse` to return to the compact
view, or `/todo` to inspect the recorded list after it clears.

Tool activity starts hidden. **Ctrl+Shift+O** changes that saved preference.
With activity visible, **Ctrl+O** expands the output.

OMP emphasizes plain progress labels such as `Step 1/3:` and `Phase 2/4:`
when they start a line in an assistant reply. The native renderer changes
only the terminal display. `./install.sh --ai-workflow` installs it.

### Reviewing a diff

In Neovim, press `Space a` to see the Atlas shortcuts.

| Key | Action |
| --- | --- |
| `Space a d` | Review uncommitted changes |
| `Space a p` | Open GitHub queues for your PRs, review requests, optional team and current repo |
| `Space a r` | Pick a pull request in this repo |
| `Space a .` | Review the current branch’s pull request |
| `Space a n` | Read local review notes for this repo |

Use `:Atlas review <PR URL>` for a specific pull request or
`:Atlas diff main...HEAD` to compare the current branch with main. Atlas
looks for local clones under `~/dev/<owner>/<repo>` and prefers the current
checkout. Press Enter on a changed file to focus its diff.

In a terminal, use `tuicr pr <PR URL>` from
any directory or `tuicr -w` in the checkout containing the edits. The
working-tree view refreshes every two seconds. Press `c` on a line to
comment, `y` to copy your review, and `:wq` to save and exit.

In Herdr, Ctrl-click a PR link to open tuicr. In tmux, press **Ctrl+A**,
then **Shift+G**, to open the review picker in a floating pane. For work in
another checkout, tell the agent “Use the tuicr skill to open a review of
the uncommitted changes in [absolute worktree path].” The skill opens a
sibling pane in Herdr or tmux and returns your exported notes.

On a new Mac, the Brewfile supplies tuicr and `vim.pack` installs Atlas.
Install the [upstream skill](https://github.com/agavra/tuicr/tree/v0.30.0/skills/tuicr)
in `~/.agents/skills/tuicr`, then run `./install.sh --review-tools` to share
it with Claude and OMP and link the review settings. Install the PR-link
handler with `herdr plugin install tomasvarga/herdr-pickr --ref e393ef593e44d2497f43d20aa7b0e4a26ea3d445`.

## What's deliberately absent

- **`ai-claude-specialist`** — the built-in `claude-code-guide` agent covers
  Claude Code, Agent SDK, and API questions.
- **Stack classification and multi-step breakdown** — the built-in `Explore`
  agent and plan mode already do that, and a read-only planner can only hand
  back text the main loop must re-execute.
- **Dead-code hunting** — `staticcheck` and `go tool deadcode` do it better
  than a prompt, and the main loop can just run them.
- **Rules or agents for stacks this machine doesn't have.** The set is sized
  to the evidence in `~/dev` and the Brewfile, not to what might be useful
  someday. No Rust: the idiom reviewer dropped its Rust section for that
  reason.

## Adding one

- **A rule**: `rules/<topic>.md` with `paths:` frontmatter (required — see
  above), under ~150 lines, idioms and sharp edges only, no pinned versions.
- **A subagent**: only when isolation is the point. `description:` is a
  routing sentence (when to use it, ≤ ~220 chars, "use proactively" if it
  should fire unasked); scope `tools:`/`disallowedTools:` to the job; `name:`
  must be unique — a duplicate silently shadows another agent.
- **A skill**: give `description` the request that should trigger it. Put the
  expected result and any permission boundary near the top. When a step needs
  another procedure, link its owning file and say when to read it. For a
  dependency installed outside this repo, name the skill and its discovery
  location. Try a matching request and a nearby request that should go elsewhere.

For personal entries under `.claude/`, run `./install.sh` to refresh the
per-entry links. For a personal skill that Codex should also discover in
other checkouts, add its `~/.agents/skills` link in `link_ai_workflow`.

Keep a repository's own procedures in its `.agents/skills/` directory.
Codex and OMP discover them when launched in that checkout. Eng-mode checks
for `project-standards` and `verify-project` there or in `.omp/skills/`
before starting a code change.

For a private Atlas review, OMP exposes `atlas_notes_list` and
`atlas_notes_add`. Claude and Codex can list, add, update or delete the
same local notes with `atlas-notes`. Run `atlas-notes --help` for examples
and `./install.sh --review-tools` to link the adapter and
CLI. The optional `~/.config/atlas/github-team` file takes one `org/team`
slug for the third queue in `:Atlas pulls github`.
