# OMP reviewers

These definitions expose the existing personal reviewers to OMP's `task` tool.
Their review procedures remain in `.claude/agents/`; the OMP definitions read
those files so there is one procedure to maintain for each reviewer.

| Agent | Procedure | OMP model role |
|---|---|---|
| `code-reviewer` | `.claude/agents/code-reviewer.md` | `@adversary` |
| `idiomatic-code-reviewer` | `.claude/agents/idiomatic-code-reviewer.md` | `@review` |

Run `./install.sh --omp-agents` to link just these definitions, or the regular
installer to link all managed files. The destination is
`~/.omp/agent/agents/<name>.md`. The shared procedures must also be installed by
the normal dotfiles setup. Start a fresh OMP session to see the updated roster.

These agents report findings and do not delegate. Their tool lists omit edit
and write; shell access is for read-only inspection by instruction, not an OS
sandbox. They do not replace Eng's built-in agents. The lead session can call
them by name, including from a skill such as `review-billing-pr`; workers with
restricted spawn lists may not call them directly.

Keep generic reviewers here, private billing knowledge and billing-specific
skills in their private source directory, and Eng's workflow skills in the Eng
checkout. OMP discovers them together; they do not need to share a repository.
