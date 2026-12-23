---
name: verify-project
description: Use when testing a dotfiles change or checking commit readiness. Choose checks for the changed installer, shell, editor, or agent configuration.
---

# Verify project

Choose checks for the changed surface. Read the diff first and run
`git diff --check`. For installer/shell changes run `bash -n install.sh` and the
relevant shell syntax checks. Run `make test` to exercise link creation, backups,
target resolution and a second idempotent install in disposable homes. Extend
the test for new installer behavior. Keep tests out of the real home.

For tmux changes, run `make test-tmux` on the target build. It loads the
configuration and exercises snapshot restores on private sockets.
For Neovim changes, confirm `nvim --version` resolves to nightly, run
`make -C .config/nvim fmt-check test` and inspect the health warnings.
For skills, validate metadata and follow a realistic task through
the actual runtime to check discovery and selective loading. For other changes,
use the applicable path rule and the tool's own validation.

Report commands, observed behavior, and untested surfaces. A contract parsing
success proves configuration only; it does not prove behavior or a full install.
