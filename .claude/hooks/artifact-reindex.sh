#!/bin/sh
# PostToolUse(Artifact). Refresh the index belonging to the local source.
# Local-only edits in any client follow the filing skill's refresh step.
set -u

source_path=$(jq -er '
  (.tool_input.file_path // ".") as $p | select($p | type == "string") |
  if ($p | startswith("/")) then $p
  elif (.cwd | strings | startswith("/")) then .cwd + "/" + $p
  else empty end
' 2>/dev/null) || exit 0
physical_dir() {
  CDPATH='' cd -P "$1" 2>/dev/null && pwd -P
}
directory=$(physical_dir "$(dirname "$source_path")") || exit 0
docs=$(physical_dir "$HOME/dev/billing-docs") || docs="$HOME/dev/billing-docs"
knowledge=$(physical_dir "$HOME/dev/billing-knowledge") || knowledge="$HOME/dev/billing-knowledge"
case "$directory/" in
  "$knowledge/"*)
    [ -f "$knowledge/tools/knowledge.py" ] || exit 0
    python3 "$knowledge/tools/knowledge.py" refresh >/dev/null ;;
  "$docs/"*)
    [ -f "$docs/tools/build-index.py" ] || exit 0
    python3 "$docs/tools/build-index.py" >/dev/null ;;
esac
