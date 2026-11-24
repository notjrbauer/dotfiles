---
name: verify-project
description: Run the relevant repository checks and report evidence and missing prerequisites.
---

# Verify project

Choose checks for the changed surface. Read the diff first and run
`git diff --check`. For installer/shell changes run `bash -n install.sh` and the
relevant shell syntax checks. Exercise installer link creation, replacement backup,
and a second idempotent run in a disposable home; verify realpath resolves to the
intended source. Never exercise a full install against the real home just for a test.

For Neovim changes, run `nvim --headless` with the changed config and inspect
`:checkhealth`. For skills, validate metadata and follow a realistic task through
the actual runtime to check discovery and selective loading. For other changes,
use the applicable path rule and the tool's own validation.

Report commands, observed behavior, and untested surfaces. A contract parsing
success proves configuration only; it does not prove behavior or a full install.
