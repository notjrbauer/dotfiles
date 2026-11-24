---
name: project-standards
description: Repository conventions and source-of-truth rules for engineering work here.
---

# Project standards

Read root `AGENTS.md` and `.claude/CLAUDE.md`; they own repository and global rules.
Load the relevant `.claude/rules/` file for the changed paths. Preserve existing
edits and use the neighboring implementation as the pattern.

Managed home files are symlinked from this repository through `install.sh`; new
managed files need a link there. Preserve backup and idempotence behavior.
Keep company material and secrets out of this public repository. The Brewfile
is curated; generated files change through their generator. Commit only when asked.
