# EchoSpool on demand

EchoSpool lets Codex, Claude Code and interactive OMP consult an independently
running agent over A2A. The sibling `../echospool` checkout owns the shared
caller skill and Herdr launcher. The section names below refer to
`../echospool/README.md`. Install the links from this checkout.

```sh
./install.sh --echospool
```

Set `ECHOSPOOL_SOURCE` to an absolute checkout path when it lives elsewhere.
The installer links the same skill into `~/.agents/skills/echospool` for Codex
and `~/.claude/skills/echospool` for Claude Code. The launcher is linked at
`~/.local/bin/herdr-echospool`. Existing real files and foreign symlinks receive
the installer's normal backup treatment. Rerunning keeps existing correct links.

## Review a working tree

Install one CLI from the sibling checkout. Keep Kafka running and sign in to
the requested native client. From Codex, Claude Code or OMP, ask “Use EchoSpool
with Fable 5.2 xhigh to review this working tree and verify the findings.”
The shared skill sends one brief. The reviewer can list, search and read the
screened checkout. Fable runs through native Claude Code. OMP can be the caller.

```sh
(cd ../echospool && GOBIN="$HOME/.local/bin" go install ./cmd/echospool)
echospool providers
echospool agent -preview
```

Inspect the selected files and exclusions. Use `-include-untracked` for both
preview and submission if approved new files belong in scope. Kafka retains exchanges.
The provider can receive the selected contents and charge for turns.

Use the preview's `revision` and your actual caller label (`codex`, `claude`
or `omp`). The default reviewer is native Claude Code with Fable 5.2 at
`xhigh`. OMP is only a caller for Fable. For native Codex add
`-runtime codex -model ID` and choose a supported effort.

```sh
echospool agent -caller codex -workflow dotfiles-123 -step inspect \
  -revision "$revision" -async 'Trace startup. Check shortcuts and cite reproducible bugs.'
echospool agent pickup -caller codex -workflow dotfiles-123 -step inspect
```

The first request starts the shared receiver. To recover an existing task,
run only the pickup command with its original caller, workflow and step.
Pickup still works after idle shutdown. Answer a question in a new step with `-task ID -context ID` on
the same workflow and revision. For a follow-up after completion, keep
`-context ID` and omit `-task`. Check uncertain sends before retrying.

[Agent activity](http://127.0.0.1:18082/#activity) shows local receipts,
native activity and matching exchanges. A heartbeat only confirms a receiver
sample. Look for a completed task and verify its answer locally. A specialist
team requires an explicit private plan. See `docs/specialist-teams.md` in
the EchoSpool checkout.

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

Ask for a scout when you want a path traced with file and line references.
A separate scout before a review costs another model turn. For snapshot
examples, see “Review files or trace a code path” in the EchoSpool README.
The receiver stops after ten idle minutes. The next request or legacy task lookup
restarts it. An empty inbox roster is normal.

On macOS, follow “Inspect a conversation” in the EchoSpool README. Run the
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
For peer configuration, see “Find an agent by what it can do” in the EchoSpool README.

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
below. “Start the reviewer” in the EchoSpool README
covers plain terminal startup, returning clarification and reading the result.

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
