#!/bin/sh
# PostToolUse on Bash. Use the same command and socket parsing as PreToolUse.
exec "$(dirname "$0")/tmux-guard.sh" --record
