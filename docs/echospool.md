# EchoSpool reviews and teams

Use the shared `echospool` skill when someone asks for EchoSpool. Codex,
Claude Code or OMP can lead the work from the terminal. The lead recommends
the reviewers, handles their questions and checks the evidence.

## Choose a review

| Request | Start with |
| --- | --- |
| “Review this working tree.” | [One workspace reviewer](#review-a-working-tree). Inspect the preview and exclusions first. |
| “Review this PR.” | One read-only reviewer at the exact revision. Add a documentation specialist if requested or if the sources disagree. |
| “Review our E2E implementation.” | An implementation reviewer and an independent QA reviewer. Compare their findings by case and revision. |
| “Check and fix our E2E flow.” | Backend, frontend and QA reviewers on the same cases. Reproduce a failure before proposing a writer and a separate patch review. |

Try a recommendation without starting any agents.

```sh
echospool plan 'Check and fix our E2E flow'
```

The CLI recognizes a limited set of phrases. If it asks questions, give the
lead your original request with its constraints. Keep the requested models,
accounts and exclusions. A review alone never authorizes running an E2E
test, sending live test transactions, changing code or applying a patch.

Group covered reviews in one objective per checkout. Use a graph for
eligible single-task objectives across checkouts. Show each role, revision,
file grant and limit before asking for launch approval. A graph approval
covers its listed objectives. Check any uncovered review separately.

Specialists only receive the context and tools granted to them. Pass the
relevant case IDs, evidence and acceptance criteria. For a specialist who
needs to look up more evidence, grant `team_knowledge` access to the approved
sources at their pinned revisions. A lead's MCP connections and skills
do not automatically carry over.

## Install the shared skill

The sibling `../echospool` checkout owns the skill and Herdr launcher.
Install the links from this checkout. Use the shared skill for commands
and permission checks.

```sh
./install.sh --echospool
```

Set `ECHOSPOOL_SOURCE` to an absolute checkout path when it lives elsewhere.
Codex and OMP read `~/.agents/skills/echospool`. Claude Code reads
`~/.claude/skills/echospool`. Both links point to the same skill.
The installer also links the launcher at
`~/.local/bin/herdr-echospool`. Existing real files and foreign symlinks receive
the installer's normal backup treatment. Rerunning keeps existing correct links.

## Review a working tree

Keep Kafka running and sign in to the requested native client. From Codex,
Claude Code or OMP, ask “Use EchoSpool with Fable 5.2 xhigh to review this
working tree and verify the findings.” The default reviewer runs in native
Claude Code. OMP can be the caller. The reviewer can list, search and read
the screened checkout.

Install the CLI once from the dotfiles root.

```sh
(cd "${ECHOSPOOL_SOURCE:-../echospool}" && GOBIN="$HOME/.local/bin" go install ./cmd/echospool)
```

In the checkout you want reviewed, compare routes and preview the selection.
A stopped on-demand receiver starts on the first approved request.

```sh
echospool discover -routes
echospool agent -preview
```

Check the paths, exclusions and contents. The provider can receive every
selected file. Kafka retains the brief and replies. Each turn can use
allowance. Include `-include-untracked` on both preview and submission only
when the new files are approved. For a diagnosis another agent will act on,
use `-evidence` on both commands and check the citations before handing it on.

Set `revision` to the previewed revision. For each new review, replace
`dotfiles-123` with a unique workflow and use your actual caller (`codex`,
`claude` or `omp`). For a native Codex reviewer, check `echospool providers`
and add `-runtime codex -model ID`.

```sh
echospool agent -caller codex -workflow dotfiles-123 -step inspect \
  -revision "$revision" 'Trace startup. Check shortcuts and cite reproducible bugs.'
```

### Resume a review in another session

Keep the original checkout, route, caller and workflow. Start with the
workflow summary. Add `-wait 10m -notify` to ring the terminal bell when work
finishes or needs attention. Closing the terminal ends the wait and
leaves the review alone.

```sh
echospool agent resume -caller codex -workflow dotfiles-123
```

| What you need | Command for this example |
| --- | --- |
| Wait for an asynchronous step | `echospool agent wait -caller codex -workflow dotfiles-123 -step inspect` |
| Read the saved receipt, even after idle shutdown | `echospool agent pickup -caller codex -workflow dotfiles-123 -step inspect` |
| Find live questions | `echospool agent questions -caller codex -workflow dotfiles-123` |
| Check whether a follow-up is available | `echospool agent threads -caller codex -workflow dotfiles-123` |

Only answer a step listed in `questions`. Use a new step with `-answer inspect`
for a question or `-followup inspect` when the completed step shows
`resume=followup`. The [dashboard](http://127.0.0.1:18082/#activity) is
optional. A heartbeat only shows receiver activity. Check the saved task
and verify findings locally.

On `inspection`, reconcile the original receipt and any side effects.
Never replay a turn or acknowledge it automatically. Acknowledgment can
release queued work. Use `agent cancel-workflow` only to close a workflow
permanently. Cancellation cannot undo work already performed.

### Find the original work

Open [Runs](http://127.0.0.1:18082/) for participants and results, or
[Agent activity](http://127.0.0.1:18082/#activity) for registered schedules.
Answer questions in the lead terminal. The dashboard is optional.

| Saved work | Read it without starting a new review |
| --- | --- |
| One objective | `echospool team objective status BUNDLE` |
| Cross-checkout graph | `echospool team objective graph status GRAPH` with the original graph file |
| Registered schedule | `echospool team schedule status ID` |
| Managed team | `echospool team resume ID` |

Use the original state directory and broker. A missing dashboard entry
does not mean a run failed. Inspect the receipt before considering a retry.
Follow the shared skill for launch approvals. Only the operator can answer
an interactive launch prompt. Accepting the result is a separate decision.

### Reconnect to a specialist team

Use `echospool team resume ID -wait 10m -notify` for an approved team.
Read worktree paths with `echospool team status ID` and replies with
`echospool handoff SENDER REQUEST_ID`. Inspect a lost worker before
authorizing a replacement. `echospool team cancel ID` withdraws the grant.
See `docs/specialist-teams.md` in the EchoSpool checkout for plans and limits.

## Review selected files

Use this route for an explicit selection, legacy task or batch audit.
For an ordinary repository review, use [the workspace workflow](#review-a-working-tree).

`echospool demand` manages the same receiver. Older `echospool-demand`
launchers can point to the CLI. Keep one receiver on the shared Kafka
route. If port 18087 is busy, check the original `XDG_STATE_HOME` and
port settings. Use `echospool demand task ID` for existing snapshot and
text tasks. Avoid resending them through the new command.

The installer links `echospool-snapshot` when the checkout provides it.
For a focused review, `demand delegate` accepts up to 1 MiB on stdin.
Check the brief before sending it. Kafka records the exchange and Anthropic
receives the text. Exclude credentials and private material.

```sh
echospool demand delegate -caller codex -workflow dotfiles-123 \
  -step shell -skill code-review -async < approved-shell.txt
echospool demand task TASK_ID
```

For an explicit file-by-file audit, check that `echospool demand ensure` reports `RepositoryTools: true`.
The helper runs one paid `repo-review` task per batch. Each can use Glob,
Grep and Read across a temporary copy of **all** selected files.

```sh
brief='Review the working tree for reproducible defects and missing tests.'
selection=(--repo "$PWD" --full-repo --include-untracked)
printf '%s' "$brief" | echospool-snapshot "${selection[@]}"
printf '%s' "$brief" | echospool-snapshot "${selection[@]}" --show-batch 1
```

Inspect every batch, the exclusions and the task count. Add `--exclude`
patterns as needed and preview again. After approval, use the preview's
SHA-256, the actual caller and a unique workflow ID.

```sh
digest='paste-the-approved-preview-sha256-here'
printf '%s' "$brief" | echospool-snapshot "${selection[@]}" \
  --send "$digest" --caller codex --workflow dotfiles-123 --step audit
```

Repeat the identical command to resume. Check `coverage.json` for completed
line ranges and exclusions, then verify the findings in `findings.md`.

For a trace of approved text, check `echospool discover -routes -skill repo-scout`.
Use the workspace reviewer when the trace needs file tools. A separate
scout costs another model turn. Only use the Docker OMP scout on explicit
request. See `docs/review-routes.md` in the EchoSpool checkout for examples.
The receiver stops after ten idle minutes. The next request or legacy task lookup
restarts it. An empty inbox roster is normal.

On macOS, see `docs/operations.md` in the EchoSpool checkout. Run the
observer installer with `--text` to see retained messages at
[the local dashboard](http://127.0.0.1:18082/).
The login service saves metadata only. Use `--no-text` to hide live text.

## Find a peer by skill

Ask “Use EchoSpool to find a Go reviewer for this diff and its tests. Verify
the findings locally.” OMP also discovers the shared caller skill in `~/.agents/skills`.
The caller reads live Agent Cards from configured origins and selects a peer
that advertises the requested skill. To see what is available, run these
metadata-only commands.

```sh
echospool discover
reviewer=$(echospool discover -skill go-diff-review -one) &&
  a2a card get "$reviewer"
```

If several reviewers match, inspect `echospool discover -skill go-diff-review`
and select one with `-peer ID`. With zero matches, check the configured origins
and whether the service is running. Atlas and Nova are the default peer IDs.
Atlas implements the built-in Go review. It receives the selected text, can
ask for clarification and returns a review artifact. Keep the chosen origin,
task ID and context ID when replying to a clarification.
For peer configuration, see “Find an agent by what it can do” in the
EchoSpool checkout’s `docs/peers.md`.

## Choose where new work belongs

| Need | Where it runs |
| --- | --- |
| Apply a writing mode, save a file artifact or follow a project checklist | The current client loads the relevant local skill. In OMP, eng-mode coordinates the session's work. |
| Scout a checkout or give a diff a fresh local review | A native subagent gets a bounded task and returns findings. See the [existing agents and OMP adapters](../.claude/agents/README.md). |
| Consult the same independent specialist from several clients | The specialist runs its own service and publishes an Agent Card with the skills it implements. Its process owns its tools, access and task state. |

Adding a local `SKILL.md` makes instructions available to the clients that
discover it. To offer that behavior over A2A, implement and test it on the
receiving service before advertising it on its card.

## Run a built-in recipient from Herdr

To start Atlas from Herdr after Kafka is ready, run
`ECHOSPOOL_OMP_LOGIN=1 ECHOSPOOL_MODEL=anthropic/claude-sonnet-4-6 herdr-echospool --review "$PWD" "$HOME/.local/state/echospool/atlas-review"`
to use your existing OMP Anthropic login. You can also use the reviewer state path for
its isolated login. The general Nova launcher uses the separate path shown
below. See “Start the reviewer” in the EchoSpool checkout’s `docs/peers.md`
for terminal startup, clarification and result retrieval.

Build `echospool` and install the official `a2a` CLI separately. With Kafka
running, start the launcher from a Herdr pane:

```sh
herdr-echospool /absolute/synthetic-workspace /absolute/echospool-state
```

It creates a separate workspace for OMP and its gateway. Herdr reuses a
caught-up all-peer EchoSpool observer on the same broker. When the requested
port is free, it starts an observer in a third pane. The launcher does
not install plugins, enable unrestricted execution or change global prompts.
Ask Codex or Claude Code to use the EchoSpool skill for the same standard A2A
call. Supply only the synthetic question or the project context explicitly
chosen for the recipient. A shared dashboard keeps its preview setting.
Set `ECHOSPOOL_OBSERVER_TEXT=0` when launching Herdr for a metadata-only view.
Select a conversation to follow its turns, or choose **Needs attention** to
find a late reply or routing problem. **Kafka trace** shows the underlying
topic, partition and offset.

For an OAuth login, authenticate the receiver's dedicated home once. Run this
in an interactive terminal, using the same state path you pass to the launcher.

```sh
state="$HOME/.local/state/echospool/nova"
mkdir -p -m 700 "$state" "$state/home"
env -i HOME="$state/home" PATH="$PATH" TERM="${TERM:-xterm-256color}" omp login anthropic
```

For a provider credential supplied by the environment, set
`ECHOSPOOL_PROVIDER_ENV` to the variable name already available in the new
receiver pane. `ECHOSPOOL_MODEL` selects the provider/model.
`ECHOSPOOL_CONTEXT_FILE` names a workspace-relative synthetic file supplied
explicitly to the tool-free recipient.

Run `herdr-echospool --help` for broker and port overrides. Stop the workspace
whose ID the launcher prints when finished; leave unrelated workspaces alone.
