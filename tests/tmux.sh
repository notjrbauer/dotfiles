#!/usr/bin/env bash
# Exercise the actual hooks. Each server gets a private socket directory so
# the snapshot helper sees a default server without touching the live one.
set -euo pipefail
unset CDPATH TMUX TMUX_PANE
cd "$(dirname "$0")/.."
tmp=$(mktemp -d /tmp/dotfiles-tmux.XXXXXX)
export HOME="$tmp" XDG_CONFIG_HOME="$PWD/.config" SHELL=/bin/sh
helper="$XDG_CONFIG_HOME/tmux/tmux-snapshot"
cleanup() {
  for socket in "$tmp"/*/tmux-*/default; do
    [ -S "$socket" ] || continue
    tmux -S "$socket" kill-server 2>/dev/null || true
  done
  rm -rf "$tmp"
}
trap cleanup EXIT
ln -s "$PWD/.tmux.conf" "$HOME/.tmux.conf"
cd "$tmp"

server() {
  export TMUX_TMPDIR="$tmp/$1" XDG_STATE_HOME="$tmp/$1/state"
  mkdir -p "$XDG_STATE_HOME/tmux"
  snap="$XDG_STATE_HOME/tmux/snapshot"
}

expect_panes() {
  local attempt
  for ((attempt=0; attempt<50; attempt++)); do
    if [ -f "$snap" ] && [ "$(wc -l < "$snap")" -eq "$1" ]; then return 0; fi
    sleep 0.05
  done
  echo "Expected $1 saved panes in $snap" >&2
  exit 1
}

server original
pane=$(tmux new-session -d -s project -P -F '#{pane_id}' -x 160 -y 50)
# tmux can start a server even when it rejects part of the configuration.
# An explicit reload reports the offending commands and returns failure.
tmux source-file "$HOME/.tmux.conf"
[ "$("$helper" path)" = "$snap" ]
tmux split-window -d -h -c "$TMUX_TMPDIR"
expect_panes 2
tmux set-option -p -t "$pane" @claude_session 12345678-1234-5678-9abc-def012345678
"$helper" save
grep -q '12345678-' "$snap"
cp "$snap" "$tmp/saved"

# Both starting a server and restoring beside an existing session used to
# rotate away the resume ID before the saved layout had been applied.
for mode in cold warm; do
  server "$mode"
  cp "$tmp/saved" "$snap"
  panes=2
  if [ "$mode" = warm ]; then
    tmux new-session -d -s recovery
    panes=3
  fi
  "$helper" restore
  [ "$(tmux list-panes -a | wc -l)" -eq "$panes" ]
  cmp "$tmp/saved" "$snap"
  extra=$(tmux split-window -d -P -F '#{pane_id}' -t '=project:')
  expect_panes "$((panes + 1))"
  tmux kill-pane -t "$extra"
  expect_panes "$panes"
done
echo "tmux snapshot checks passed"
