# Claude permission rules

This draft records the tmux checks that informed the
[Claude settings template](../.claude/settings.template.json). The examples
below describe the earlier rules. Check the template for fresh installs and
`~/.claude/settings.json` for this machine. Reinstalling preserves that file.

The original tests used tmux 3.7c with a disposable socket.

## Pane creation can execute a command

`Bash(tmux new-session -d *)` was in `allow`. The trailing argument to
`new-session` can run a shell command. The original test created a file
without prompting.

```
tmux new-session -d 'touch /tmp/pwn-proof'   → file created, no prompt
```

`new-window` and `split-window` also accept commands. The original rules
checked the outer command, so a deny rule for `kill-server` missed it
inside a `new-session` argument.

The template leaves session, window and pane creation out of `allow`.
The active permission mode determines how Claude handles each request.

## Prefixes and aliases

tmux accepts unambiguous prefixes and short aliases. A rule for the full
command can miss both. The original tests covered these spellings.

| Earlier rule | Other spellings |
| --- | --- |
| `Bash(tmux attach*)` | `tmux a`, `tmux at`, `tmux att` |
| `Bash(tmux kill-pane*)` (ask) | `tmux killp` |
| `Bash(tmux kill-window*)` (ask) | `tmux killw` |
| `Bash(tmux kill-session*)` (ask) | `tmux kills` |
| No matching rule | `neww`, `splitw` |

Check `tmux list-commands` on the installed version when updating the rules.
For example, `kill-se` could mean either `kill-server` or `kill-session`.

## Default socket

Commands normally omit `-L` and `-S`. Rules for explicit socket names
cannot match that omission. The template also checks verbs such as
`kill-server` and asks before `run-shell`, which accepts a shell command.

## Limits

Shell wrappers, global flags and alternative spellings can change which
rules match. The shell hooks check common direct commands. A rule that
denies `Read(~/.zshenv.local)` applies to that tool and does not prevent
a subprocess from reading the file.
