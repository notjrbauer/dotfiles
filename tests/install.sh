#!/usr/bin/env bash
# Exercise the working tree without changing this checkout's hooks or the user's home.
set -euo pipefail
fail() { echo "Installer check failed on line ${BASH_LINENO[0]}" >&2; exit 1; }
trap fail ERR
unset CDPATH
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
tmp=$(cd "$tmp" && pwd -P)
repo="$tmp/dot files"
mkdir "$repo"
git ls-files --cached --others --exclude-standard -z |
  while IFS= read -r -d '' file; do
    if [ -e "$file" ] || [ -L "$file" ]; then printf '%s\0' "$file"; fi
  done | tar -cf - --null -T - | tar -xf - -C "$repo"
cd "$repo"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR
unset XDG_CACHE_HOME XDG_DATA_HOME ZDOTDIR ECHOSPOOL_SOURCE
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/config dir" CODEX_HOME="$tmp/codex"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$tmp/gitconfig"
mkdir "$HOME" "$tmp/config target"
ln -s "$tmp/config target" "$XDG_CONFIG_HOME"
git init -q
git config --global core.hooksPath "$tmp/other-hooks"
mkdir "$tmp/linked"
ln -s "$repo/.claude" "$tmp/linked/.claude"
if HOME="$tmp/linked" ./install.sh > "$tmp/linked-run" 2>&1; then fail; fi
grep -q 'inside the dotfiles checkout' "$tmp/linked-run"
[ ! -L .claude/CLAUDE.md ]
[ ! -e .claude/settings.json ]
ln -s "$repo/.agents" "$tmp/linked/.agents"
ln -s "$tmp/linked/.local/share/private-skills/gone" .agents/skills/gone
if HOME="$tmp/linked" ./install.sh --private-skills > "$tmp/linked-run" 2>&1; then fail; fi
grep -q 'inside the dotfiles checkout' "$tmp/linked-run"
[ -L .agents/skills/gone ]
echo original > "$HOME/.gitconfig"
ln -s "$tmp/missing" "$XDG_CONFIG_HOME/nvim"
./install.sh >/dev/null
[ "$HOME/.gitconfig" -ef .gitconfig ]
[ "$XDG_CONFIG_HOME/nvim" -ef .config/nvim ]
if command -v zsh >/dev/null; then
  # Load the installed bootstrap without starting plugins or a login shell.
  env -u STARSHIP_CONFIG zsh -f -c '
    source "$HOME/.zshenv"
    [[ $STARSHIP_CONFIG -ef .config/starship.toml ]]'
  STARSHIP_CONFIG="$tmp/custom.toml" zsh -f -c '
    source "$HOME/.zshenv"
    [[ $STARSHIP_CONFIG == "$1" ]]' zsh "$tmp/custom.toml"
fi
# Exercise the installed hook pair with synthetic tool events. No tmux server
# is started, and the same pane ID on a different server stays off limits.
if command -v jq >/dev/null; then
  hooks="$HOME/.claude/hooks"
  if command -v stylua >/dev/null; then
    # A nested working directory must still use the checkout's Lua style.
    mkdir -p "$tmp/lua/nested"
    echo 'indent_type = "Spaces"' > "$tmp/lua/.stylua.toml"
    printf 'if ... then\n    print(...)\nend\n' > "$tmp/lua/nested/example.lua"
    lint_lua() {
      jq -nc --arg path "$tmp/lua/nested/example.lua" '{tool_input:{file_path:$path}}' |
        (cd "$tmp/lua/nested" && "$hooks/lint-on-edit.sh")
    }
    lint_lua > "$tmp/result"
    [ ! -s "$tmp/result" ]
    echo 'print(  1)' >> "$tmp/lua/nested/example.lua"
    lint_lua | jq -e '.hookSpecificOutput.additionalContext | contains("stylua")' >/dev/null
  fi
  if command -v shellcheck >/dev/null; then
    for shell in zsh fish bash; do
      printf "#!/usr/bin/env %s\necho \$1\n" "$shell" > "$tmp/script"
      jq -nc --arg path "$tmp/script" '{tool_input:{file_path:$path}}' |
        "$hooks/lint-on-edit.sh" > "$tmp/result"
      if [ "$shell" = bash ]; then
        grep -q SC2086 "$tmp/result"
      else
        [ ! -s "$tmp/result" ]
      fi
    done
  fi
  hook_event() {
    jq -nc --arg cmd "$1" '{session_id:"abcd",tool_input:{command:$cmd},tool_response:{stdout:"%2\n"}}'
  }
  # Only the subcommand's own flags count. Socket names, option values
  # and the command being launched can all contain the same letters.
  for cmd in 'tmux -Ldev new-window' 'tmux new-window -ndev git diff -d' \
             'tmux split-window -h docker run -d image' 'tmux -Lproj capture-pane' \
             'tmux -L agent-test list-panes \; send-keys -t %9 q' \
             "tmux list-panes -F '#(example)'" "tmux display-message -p '#(example)'" \
             "tmux list-panes ';' new-window" 'tmux list-panes ";" capture-pane'; do
    hook_event "$cmd" | "$hooks/tmux-guard.sh" |
      jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null
  done
  for cmd in 'tmux split-window -c /tmp -dh -l 40% bash' 'tmux capture-pane -pJ -S -200' \
             "tmux list-panes -F '#{pane_id}'" "tmux display-message -p '#{pane_title}'" \
             "tmux new-window -d 'make test; read answer'"; do
    hook_event "$cmd" | "$hooks/tmux-guard.sh" > "$tmp/result"
    [ ! -s "$tmp/result" ]
  done
  hook_event "tmux -L agent-test new-window -d -P -F '#{pane_id}' \\
    'make test'" | "$hooks/tmux-record-pane.sh"
  hook_event 'tmux -L agent-test send-keys -t %2 q' | "$hooks/tmux-guard.sh" > "$tmp/result"
  [ ! -s "$tmp/result" ]
  hook_event "tmux -L agent-test send-keys 'text -t %2 here'" | "$hooks/tmux-guard.sh" |
    jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null
  hook_event 'tmux send-keys -t %2 q' | "$hooks/tmux-guard.sh" |
    jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null
  hook_event "tmux -S '/tmp/test socket' send-keys -t %2 q" | "$hooks/tmux-guard.sh" |
    jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null
  hook_event "tmux -S '/tmp/test socket' new-window -d -P -F '#{pane_id}'" | "$hooks/tmux-record-pane.sh"
  hook_event "tmux -S '/tmp/test socket' send-keys -t %2 q" | "$hooks/tmux-guard.sh" > "$tmp/result"
  [ ! -s "$tmp/result" ]
  for cmd in 'git push origin +HEAD:main' "git push origin '+main'" 'git push --force' \
             'rm -rf /tmp' 'rm -rf /tmp/*' 'rm -rf /private/tmp/' 'rm -rf /var/tmp/.'; do
    hook_event "$cmd" | "$hooks/destructive-guard.sh" |
      jq -e '.hookSpecificOutput.permissionDecision == "ask"' >/dev/null
  done
  for cmd in 'git push --force-with-lease' 'git push origin topic' 'rm -rf /tmp/my-project'; do
    hook_event "$cmd" | "$hooks/destructive-guard.sh" > "$tmp/result"
    [ ! -s "$tmp/result" ]
  done
fi
if [[ $OSTYPE == darwin* ]]; then
  marksman="$HOME/Library/Application Support/marksman/config.toml"
else
  marksman="$XDG_CONFIG_HOME/marksman/config.toml"
fi
[ "$marksman" -ef .config/marksman/config.toml ]
"$XDG_CONFIG_HOME/ghostty/backdrop" >/dev/null
grep -Fq "background-image = $XDG_CONFIG_HOME/wezterm/backdrops/" "$HOME/.cache/ghostty/backdrop-image"
[ "$(cat "$HOME"/.gitconfig.bak.*)" = original ]
[ "$(readlink "$XDG_CONFIG_HOME"/nvim.bak.*)" = "$tmp/missing" ]
[ "$(git config --get core.hooksPath)" = "$tmp/other-hooks" ]
# Preserve local links even if they point into this checkout.
ln -s "$repo/README.md" "$HOME/.manual"
ln -s "$repo/.claude/agents/gone.md" "$HOME/.claude/agents/gone.md.bak.1"
ln -s "$repo/.claude/agents/retired.md" "$HOME/.claude/agents/retired.md"
echo local > "$HOME/.claude/settings.json"
./install.sh > "$tmp/rerun"
if grep '^backed up' "$tmp/rerun"; then fail; fi
[ "$(cat "$HOME/.claude/settings.json")" = local ]
[ -L "$HOME/.claude/agents/gone.md.bak.1" ]
[ ! -L "$HOME/.claude/agents/retired.md" ]
make -s status > "$tmp/status"
grep -Fq "ok    $XDG_CONFIG_HOME/nvim -> $repo/.config/nvim" "$tmp/status"
make -s uninstall >/dev/null
[ ! -L "$XDG_CONFIG_HOME/nvim" ]
[ ! -L "$marksman" ]
[ -L "$HOME/.manual" ]
[ -L "$HOME/.claude/agents/gone.md.bak.1" ]
[ ! -L "$HOME/.gitconfig" ]
[ "$(cat "$HOME"/.gitconfig.bak.*)" = original ]
[ "$(cat "$HOME/.claude/settings.json")" = local ]

# Refresh a plugin's own versioned cache link without creating a second
# discoverable skill source. A link owned by someone else still gets backed up.
if command -v jq >/dev/null; then
  plugin="$HOME/.claude/plugins/cache/anthropic-plugin-directory/diagrams"
  dest="$HOME/.omp/skill-sources/diagrams"
  registry="$HOME/.claude/plugins/installed_plugins.json"
  mkdir -p "$plugin/1/skills" "$plugin/2/skills" "$(dirname "$dest")"
  ln -s "$tmp/foreign" "$dest"
  for version in 1 2; do
    jq -n --arg path "$plugin/$version" \
      '{plugins:{"diagrams@anthropic-plugin-directory":[{scope:"user", installPath:$path}]}}' > "$registry"
    ./install.sh --ai-workflow >/dev/null
    [ "$dest" -ef "$plugin/$version/skills" ]
  done
  [ "$(readlink "$dest".bak.*)" = "$tmp/foreign" ]
  echo '{"plugins":{}}' > "$registry"
  ./install.sh --ai-workflow >/dev/null
  [ ! -L "$dest" ]
fi

# Optional EchoSpool install with a synthetic source and no broker.
export ECHOSPOOL_SOURCE="$tmp/echo spool"
mkdir -p "$ECHOSPOOL_SOURCE/skills/echospool" "$ECHOSPOOL_SOURCE/scripts"
touch "$ECHOSPOOL_SOURCE/skills/echospool/SKILL.md"
for tool in herdr-echospool echospool-snapshot; do
  touch "$ECHOSPOOL_SOURCE/scripts/$tool"
  chmod +x "$ECHOSPOOL_SOURCE/scripts/$tool"
done
mkdir -p "$HOME/.local/bin"
echo original > "$HOME/.local/bin/echospool-snapshot"
mkdir -p "$HOME/.claude/skills/echospool"
echo original > "$HOME/.claude/skills/echospool/SKILL.md"
./install.sh --echospool >/dev/null 2>"$tmp/echo-warn"
grep -q 'agents may still discover' "$tmp/echo-warn"
[ "$(cat "$HOME"/.claude/skills/echospool.bak.*/SKILL.md)" = original ]
./install.sh --echospool > "$tmp/echo-rerun"
if grep '^backed up' "$tmp/echo-rerun"; then fail; fi
[ "$HOME/.claude/skills/echospool" -ef "$ECHOSPOOL_SOURCE/skills/echospool" ]
[ "$HOME/.agents/skills/echospool" -ef "$ECHOSPOOL_SOURCE/skills/echospool" ]
[ "$HOME/.local/bin/echospool-snapshot" -ef "$ECHOSPOOL_SOURCE/scripts/echospool-snapshot" ]
[ "$(cat "$HOME"/.local/bin/echospool-snapshot.bak.*)" = original ]

target="$tmp/project"
git init -q "$target"
mkdir "$target/.githooks"
mkdir "$tmp/shared-docs"
ln -s "$tmp/shared-docs" "$target/docs"
ln -s "$tmp/missing-readme" "$target/README.md"
hook="$target/.githooks/pre-commit"
ln -s "$tmp/missing-hook" "$hook"
agents-scaffold/install.sh "$target" >/dev/null
[ ! -e "$tmp/missing-readme" ]
[ ! -e "$tmp/shared-docs/decisions.md" ]
[ ! -e "$tmp/missing-hook" ]
[ -L "$hook" ]
[ "$(git -C "$target" config --get core.hooksPath)" = "$tmp/other-hooks" ]
git config --global --unset core.hooksPath
(cd "$tmp" && make -s -f "$repo/Makefile" relink >/dev/null)
[ "$XDG_CONFIG_HOME/nvim" -ef .config/nvim ]
[ "$(git config --local --get core.hooksPath)" = .githooks ]
agents-scaffold/install.sh "$target" >/dev/null
[ ! -L "$hook" ]
[ -x "$hook" ]
[ ! -e "$tmp/missing-hook" ]
[ "$(readlink "$hook".bak.*)" = "$tmp/missing-hook" ]
[ "$(git -C "$target" config --get core.hooksPath)" = .githooks ]
echo local > "$target/AGENTS.md"
chmod -x "$hook"
agents-scaffold/install.sh "$target" >/dev/null
[ -x "$hook" ]
[ "$(cat "$target/AGENTS.md")" = local ]

# Stage only synthetic lines in the disposable repo. A word ending in "sk"
# is common in option names. An actual key prefix after "+" still counts.
unset SKIP_SECRET_SCAN
echo disk-usage-threshold-percentage > sample
git add sample
.githooks/pre-commit
printf '+sk-%024d\n' 0 >> sample
git add sample
if .githooks/pre-commit > "$tmp/scan"; then fail; fi
grep -q 'looks like a credential' "$tmp/scan"

# Exercise the installed trailer policy without creating a commit.
printf 'Subject\n\nSigned-off-by: Devin Lee <d@google.com>\nReviewed-by: Jo Raider <jo@example.org>\nAssisted-by: Claude:opus\n' > "$tmp/msg"
"$target/.githooks/commit-msg" "$tmp/msg"
printf 'Assisted-by: missing-model\n' >> "$tmp/msg"
if "$target/.githooks/commit-msg" "$tmp/msg" >/dev/null; then fail; fi
printf 'Subject\n\nCo-Authored-By: Claude <noreply@anthropic.com>\n' > "$tmp/msg"
if "$target/.githooks/commit-msg" "$tmp/msg" >/dev/null; then fail; fi
printf 'Subject\n\nReviewed-by: ChatGPT <review@example.org>\n' > "$tmp/msg"
if "$target/.githooks/commit-msg" "$tmp/msg" >/dev/null; then fail; fi
printf 'Subject\n\nReviewed-by:Codex <review@example.org>\n' > "$tmp/msg"
if "$target/.githooks/commit-msg" "$tmp/msg" >/dev/null; then fail; fi

# A tarball unpacked inside another project must not reconfigure that project.
git init -q "$tmp/outer"
mkdir "$tmp/outer/dots"
cp install.sh "$tmp/outer/dots/"
cp -R .claude .githooks "$tmp/outer/dots/"
mkdir "$tmp/outer-home"
HOME="$tmp/outer-home" XDG_CONFIG_HOME="$tmp/outer-home/.config" CODEX_HOME="$tmp/outer-home/.codex" \
  "$tmp/outer/dots/install.sh" >/dev/null
if git -C "$tmp/outer" config --local --get core.hooksPath; then fail; fi

# Exercise upgrades offline with a tiny release archive and a failing binary.
unset NVIM_PREFIX NVIM_BIN_LINK
mkdir -p "$tmp/tools" "$tmp/archive/nvim/bin" "$tmp/archive/nvim/share/nvim/runtime"
export PATH="$tmp/tools:$PATH" FIXTURE="$tmp/nvim.tar.gz"
cat > "$tmp/tools/curl" <<'SH'
#!/bin/sh
while [ "$#" -gt 0 ] && [ "$1" != -o ]; do shift; done
cp "$FIXTURE" "$2"
SH
chmod +x "$tmp/tools/curl"
release() {
  printf '#!/bin/sh\n%s\n' "$1" > "$tmp/archive/nvim/bin/nvim"
  chmod +x "$tmp/archive/nvim/bin/nvim"
  tar -czf "$FIXTURE" -C "$tmp/archive" nvim
}
installer=.config/nvim/scripts/install-nvim-nightly.sh
release 'echo first'
"$installer" >/dev/null
release 'echo stable'
"$installer" stable > "$tmp/stable"
grep -Fq "'nvim-stable' does not resolve to '$HOME/.local/bin/nvim-stable'" "$tmp/stable"
[ "$("$HOME/.local/bin/nvim-stable" --version)" = stable ]
if NVIM_BIN_LINK="$HOME/.local/bin/nvim" "$installer" stable > "$tmp/refused" 2>&1; then fail; fi
if NVIM_PREFIX="$HOME/.local/nvim-nightly" "$installer" stable > "$tmp/refused" 2>&1; then fail; fi
[ "$("$HOME/.local/bin/nvim" --version)" = first ]
release 'exit 1'
if "$installer" >/dev/null; then fail; fi
[ "$("$HOME/.local/bin/nvim" --version)" = first ]
release 'echo next'
if NVIM_PREFIX="$tmp/equal" NVIM_BIN_LINK="$tmp/equal" "$installer" > "$tmp/refused" 2>&1; then fail; fi
[ ! -e "$tmp/equal" ]
mkdir "$tmp/link-failure"
printf '#!/bin/sh\nexit 1\n' > "$tmp/link-failure/ln"
chmod +x "$tmp/link-failure/ln"
if PATH="$tmp/link-failure:$PATH" "$installer" >/dev/null; then fail; fi
[ "$("$HOME/.local/bin/nvim" --version)" = first ]
# Fail the final rename after the new prefix is in place. Both the old
# release and its link must still work.
mkdir "$tmp/rename-failure"
cat > "$tmp/rename-failure/mv" <<'SH'
#!/bin/sh
if [ "$1" = -f ]; then exit 1; fi
exec /bin/mv "$@"
SH
chmod +x "$tmp/rename-failure/mv"
if PATH="$tmp/rename-failure:$PATH" "$installer" >/dev/null; then fail; fi
[ "$("$HOME/.local/bin/nvim" --version)" = first ]
"$installer" >/dev/null
[ "$("$HOME/.local/bin/nvim" --version)" = next ]
if NVIM_PREFIX="$HOME/.local" NVIM_BIN_LINK="$tmp/other" "$installer" > "$tmp/refused" 2>&1; then fail; fi
grep -q 'unmanaged prefix' "$tmp/refused"
[ "$("$HOME/.local/bin/nvim" --version)" = next ]

# An older custom install needs explicit adoption before its first upgrade.
export NVIM_PREFIX="$tmp/custom nvim" NVIM_BIN_LINK="$tmp/custom-link"
cp -R "$tmp/archive/nvim" "$NVIM_PREFIX"
ln -s "$NVIM_PREFIX/bin/nvim" "$NVIM_BIN_LINK"
release 'echo upgraded'
if "$installer" > "$tmp/legacy" 2>&1; then fail; fi
grep -q 'touch .*\.dotfiles-nvim' "$tmp/legacy"
[ "$("$NVIM_BIN_LINK" --version)" = next ]
touch "$NVIM_PREFIX/.dotfiles-nvim"
PATH="$tmp:$PATH" "$installer" > "$tmp/custom-output"
if grep -q '^note:' "$tmp/custom-output"; then fail; fi
[ "$("$NVIM_BIN_LINK" --version)" = upgraded ]
echo "Installer checks passed"
