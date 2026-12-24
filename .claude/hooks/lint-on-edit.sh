#!/bin/sh
# lint-on-edit — PostToolUse hook on Edit|Write|MultiEdit. Lints the ONE file
# Claude just wrote and, if it has problems, feeds the linter output straight
# back as additionalContext so the same turn can fix it — instead of leaving a
# lint nit (shellcheck, stylua, gofmt) for the next session to find.
#
# Informational, never blocking: it does not set decision:block, so it can
# annoy but never trap. Dependency-tolerant — every linter is behind a
# command -v, so a machine without shellcheck/stylua/ruff simply skips that
# language rather than erroring. Fast: one file, one tool, no project build.
set -u

f=$(jq -r '.tool_input.file_path // empty')
[ -n "$f" ] && [ -f "$f" ] || exit 0

have() { command -v "$1" >/dev/null 2>&1; }
out=''

# Run shellcheck into $out (gcc format is one finding per line, terse).
lint_shell() { have shellcheck || return 0; d=$(shellcheck -x -f gcc "$f" 2>&1) || out="shellcheck:
$d"; }

# Blank fenced code but preserve line numbers. Quoted errors can still
# trigger a match, so the suggestions are advisory.
lint_prose() {
    prose=$(awk 'BEGIN{f=0} /^[[:space:]]*```/{f=!f; print ""; next} {print (f?"":$0)}' "$f")
    d=$(printf '%s\n' "$prose" | grep -nE \
        -e '(^|[^A-Za-z])(has|have|had) been([^A-Za-z]|$)' \
        -e '([Ss]eamless|[Ee]ffortless|[Ll]everage|[Cc]rucial|[Ii]n order to|[Ii]t is worth noting|game.?chang|cutting.edge|best.in.class)')
    [ -n "$d" ] && out="Prose suggestions (ignore matches inside quotations and examples):
$d"
}

ext=${f##*/}; case $ext in *.*) ext=${ext##*.} ;; *) ext='' ;; esac

case $ext in
    lua)
        if have stylua; then d=$(stylua --search-parent-directories --check "$f" 2>&1) || out="stylua (not formatted):
$d"; fi
        if [ -z "$out" ] && have luacheck; then d=$(luacheck --no-color --codes "$f" 2>&1) || out="luacheck:
$d"; fi ;;
    go)
        if have gofmt; then d=$(gofmt -d "$f" 2>&1); [ -n "$d" ] && out="gofmt -d (needs formatting):
$d"; fi ;;
    json)
        have jq && { d=$(jq empty "$f" 2>&1) || out="invalid JSON:
$d"; } ;;
    py)
        have ruff && { d=$(ruff check "$f" 2>&1) || out="ruff:
$d"; } ;;
    sh|bash)
        lint_shell ;;
    md|mdx|markdown)
        lint_prose ;;
    '')
        # Extensionless: shell only if the shebang says so — covers the repo's
        # own tmux-snapshot / tmux-agent-state and the hook scripts.
        IFS= read -r shebang < "$f" 2>/dev/null || shebang=''
        # Match the interpreter, not the "sh" suffix in zsh or fish.
        if printf '%s\n' "$shebang" | grep -Eq '^#![[:space:]]*([^[:space:]]*/)?(env[[:space:]]+(-S[[:space:]]+)?)?(ba|da|k)?sh([[:space:]]|$)'; then
            lint_shell
        fi ;;
esac

[ -n "$out" ] || exit 0
jq -n --arg c "lint-on-edit found issues in ${f##*/}:
$out" '{hookSpecificOutput:{hookEventName:"PostToolUse",additionalContext:$c}}'
exit 0
