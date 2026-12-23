---
name: lsp-debug
description: Find symbol definitions, references and type diagnostics with language servers such as gopls. Inspect runtime values or failing tests with Delve (dlv) or a Python debugger.
---

# Navigate code and debug locally

Use a language server when the answer depends on which symbol a name resolves
to or which callers reference it. Use a debugger when a local reproduction
reaches the right code but the runtime value or branch is still unclear.
If the client lacks the relevant plugin or adapter, use the shell commands
below.

| Client | How to reach the tools |
| --- | --- |
| OMP, including Eng-mode | Use the native `lsp` and `debug` tools. If the tool list exposes them as shell commands, run `lsp --help` or `debug --help` in OMP's bash tool. For Go, select the `dlv` adapter. For Python, activate the project's environment before starting OMP and select `debugpy`. |
| Claude Code | Use the `LSP` tool for files supported by an enabled plugin such as `gopls-lsp`, `pyright-lsp` or `typescript-lsp`. Use Bash for Delve or Python's debugger. |
| Codex | Check the session's tools for language-server or debugger support. The shell commands below work without a dedicated integration. |

**Symbol lookup.** Work from the project root. In Go, run
`gopls definition file.go:LINE:COLUMN` at the identifier. For references,
use `gopls references -pos=file.go:LINE:COLUMN NAME` with the identifier's
name. Lines and UTF-8 byte columns start at 1. If `gopls references -help`
lacks `-pos`, use `gopls references file.go:LINE:COLUMN`. For diagnostics, use
`gopls check file.go` or `pyright path/to/module.py`. Other local servers
include `rust-analyzer`, `clangd`, `lua-language-server`, `zls` and `marksman`.
For those languages, the installed Neovim config enables the matching server
when you open a project file. Check the attached client with `:checkhealth vim.lsp`.

**Runtime inspection.** For a Go test, run
`dlv test ./path/to/pkg -- -test.run '^TestName$'` in a terminal. At the
Delve prompt, set `break file.go:LINE`, then `continue` and `print variable`.
In a shell tool without a TTY, pipe those commands and `exit` on separate
lines into `dlv test --allow-non-terminal-interactive ./path/to/pkg -- -test.run '^TestName$'`.
For a Go executable, start with `dlv debug ./cmd/name`. For a Python script,
run `python -m pdb path/to/script.py` with the project interpreter. In OMP,
use the native debugger to launch, set the breakpoint, continue and evaluate.
Report the frame and value you observed, end the session, and rerun the
focused test after a fix.
