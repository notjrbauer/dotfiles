#!/usr/bin/env bash
# install.sh — idempotently symlink these dotfiles into $HOME / $XDG_CONFIG_HOME.
#
# Safe to re-run. If a real (non-symlink) file already exists at a destination,
# it is moved aside to <path>.bak.<timestamp> before the symlink is created.
# --omp-agents links only the OMP reviewer definitions.
# --billing-knowledge links only skills from the existing private knowledge source.
# --private-skills shares hand-picked local skills across Claude, Codex and OMP.
# --ai-workflow links the shared workflow skills and OMP reviewers.
# --review-tools links Atlas notes, the tuicr and Herdr settings and the review skill.
# --echospool links the sibling EchoSpool skill and launcher on demand.
set -euo pipefail

# Keep the same targets when the checkout is reached through a symlink.
DOTFILES="$(CDPATH='' cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
action=install
found=0

# A parent symlink can make a destination the source itself. Resolve only
# the parent so a managed leaf symlink can still be replaced or backed up.
check_destination() {
  local dest="$1" dir
  dir=$(dirname "$dest")
  while [ ! -d "$dir" ]; do
    dir=$(dirname "$dir")
  done
  dir=$(CDPATH='' cd -P -- "$dir" && pwd -P)
  case "$dir/" in
    "$DOTFILES/"*)
      printf 'error: %s would write inside the dotfiles checkout via %s\n' "$dest" "$dir" >&2
      exit 1 ;;
  esac
}

backup() {
  local dest="$1" bak
  bak="$dest.bak.$(date +%Y%m%d%H%M%S)"
  while [ -e "$bak" ] || [ -L "$bak" ]; do bak="$bak.1"; done
  mv "$dest" "$bak"
  echo "backed up  $dest -> $bak"
  if [[ ${dest%/*} == */skills && -f "$bak/SKILL.md" ]]; then
    echo "warn: agents may still discover $bak/SKILL.md. Move the backup outside the skills directory after reviewing it." >&2
  fi
}

# Status and uninstall visit the same paths as install. A manual link to
# another file in this checkout is not a managed link.
visit_link() {
  local src="$1" dest="$2"
  [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ] || return 0
  if [ "$action" = uninstall ]; then
    check_destination "$dest"
    rm -v "$dest"
  elif [ -e "$dest" ]; then
    echo "  ok    $dest -> $src"
  else
    echo "  STALE $dest -> $src"
  fi
  found=$((found + 1))
}

link() {
  local src="$1" dest="$2"
  if [ "$action" != install ]; then
    visit_link "$src" "$dest"
    return
  fi
  if [ ! -e "$src" ]; then
    echo "skip: $src does not exist"
    return
  fi
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    echo "already    $dest -> $src"
    return
  fi
  check_destination "$dest"
  [ -d "${dest%/*}" ] || mkdir -p "${dest%/*}"
  # Back up any unexpected target, even another link into the checkout.
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    backup "$dest"
  fi
  ln -s "$src" "$dest"
  echo "linked     $dest -> $src"
}

# Link each ENTRY of a directory, leaving the destination itself a real dir.
#
# Symlinking the directory itself makes this repo the destination for anything
# that writes into it -- `lightdash install-skills --global`, a plugin
# installer, Claude Code's own /agents -- so machine-local or work-specific
# files land in a public repo without anyone choosing that. Per-entry links keep
# the repo's contents shared and everything else machine-local.
#
# Tradeoff: entries added to the repo elsewhere need a re-run to show up here.
link_children() {
  local src="$1" dest="$2" entry
  if [ "$action" != install ]; then
    if [ -L "$dest" ]; then
      visit_link "$src" "$dest"
    else
      for entry in "$dest"/*; do
        case "${entry##*/}" in README.md|*.bak.*) continue ;; esac
        visit_link "$src/${entry##*/}" "$entry"
      done
    fi
    return
  fi
  if [ ! -d "$src" ]; then
    echo "skip: $src does not exist"
    return
  fi
  check_destination "$dest"

  # Replace a whole-directory symlink left by an older install. Removing the
  # link never touches the repo it points at.
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    rm "$dest"
    echo "unlinked   $dest (was a whole-directory symlink)"
  elif [ -L "$dest" ] || { [ -e "$dest" ] && [ ! -d "$dest" ]; }; then
    backup "$dest"
  fi
  mkdir -p "$dest"

  # Drop links we own whose target has since left the repo. Real files and
  # links pointing anywhere else are left alone -- those are the user's.
  for entry in "$dest"/*; do
    [ -L "$entry" ] || continue
    case "${entry##*/}" in *.bak.*) continue ;; esac
    case "$(readlink "$entry")" in
      "$src/${entry##*/}") [ -e "$entry" ] || { rm "$entry"; echo "pruned     $entry (target gone)"; } ;;
    esac
  done

  for entry in "$src"/*; do
    [ -e "$entry" ] || continue # unmatched glob
    # The roster README is documentation for this repo, not an agent or skill.
    case "${entry##*/}" in README.md|*.bak.*) continue ;; esac
    link "$entry" "$dest/${entry##*/}"
  done
}

link_billing_knowledge() {
  local knowledge_root="$HOME/dev/billing-knowledge" skills_root name src
  local codex_home="${CODEX_HOME:-$HOME/.codex}"
  for skills_root in "$HOME/.claude/skills" "$HOME/.agents/skills"; do
    if [ -L "$skills_root" ]; then
      echo "skip: $skills_root is a directory symlink; private links need a local directory" >&2
      continue
    fi
    for name in billing-context review-billing-pr maintain-billing-knowledge stripe-invoice-collection; do
      if [ "$name" = "billing-context" ]; then
        src="$knowledge_root"
      else
        src="$knowledge_root/skills/$name"
      fi
      [ -f "$src/SKILL.md" ] || continue
      link "$src" "$skills_root/$name"
    done
  done
  # The hosted explorer needs the Codex Sites plugin.
  src="$knowledge_root/skills/update-billing-explorer"
  if [ -f "$src/SKILL.md" ] && [ ! -L "$codex_home" ] && [ ! -L "$codex_home/skills" ]; then
    link "$src" "$codex_home/skills/update-billing-explorer"
  fi
}

link_omp_skill_sources() {
  local registry="$HOME/.claude/plugins/installed_plugins.json" plugin path dest old
  [ -f "$registry" ] || return 0
  if ! command -v jq >/dev/null; then
    echo "skip: jq is required to resolve installed Claude plugin skill directories" >&2
    return
  fi
  for plugin in lkctl@lkctl livekit@livekit simple-english@simple-english \
    frontend-design@claude-plugins-official claude-md-management@claude-plugins-official \
    diagrams@anthropic-plugin-directory google-cloud-developer@google-plugins bigquery@google-plugins; do
    if ! path=$(jq -er --arg id "$plugin" '
      .plugins | objects | first(.[$id][]? | select(.scope == "user") | .installPath) // ""
    ' "$registry"); then
      echo "warn: could not read the plugin registry at $registry" >&2
      return
    fi
    dest="$HOME/.omp/skill-sources/${plugin%@*}"
    if [ -L "$dest" ]; then
      # Prune only an obsolete cache link for this plugin. Version upgrades
      # should not leave duplicate skills in OMP's discovery directory.
      old=$(readlink "$dest")
      case "$old" in
        "$HOME/.claude/plugins/cache/${plugin#*@}/${plugin%@*}/"*/skills)
          if [ "$old" = "$path/skills" ] && [ -d "$old" ]; then continue; fi
          check_destination "$dest"
          rm "$dest" ;;
      esac
    fi
    if [ -n "$path" ] && [ -d "$path/skills" ]; then
      link "$path/skills" "$dest"
    fi
  done
}

link_optional_skills() {
  local source="$1" shared="$2" entry skill
  [ ! -L "$shared" ] || return 0
  for entry in "$shared"/*; do
    [ -L "$entry" ] || continue
    if [ "$(readlink "$entry")" = "$source/${entry##*/}" ] && [ ! -f "$entry/SKILL.md" ]; then
      check_destination "$entry"
      rm "$entry"
    fi
  done
  for skill in "$source"/*/SKILL.md; do
    [ -f "$skill" ] || continue
    skill="${skill%/SKILL.md}"
    entry="$shared/${skill##*/}"
    # An independent install or another manager's link may contain local edits.
    if [ -e "$entry" ] || [ -L "$entry" ]; then continue; fi
    link "$skill" "$entry"
  done
}

link_private_skills() {
  local source="$HOME/.local/share/private-skills"
  # OMP already reads Claude's skills directory.
  link_optional_skills "$source" "$HOME/.claude/skills"
  link_optional_skills "$source" "$HOME/.agents/skills"
}

link_echospool() {
  local source="${ECHOSPOOL_SOURCE:-$(dirname "$DOTFILES")/echospool}" skills_root linked=0
  if [[ ! -f "$source/skills/echospool/SKILL.md" ||
        ! -f "$source/scripts/herdr-echospool" || ! -x "$source/scripts/herdr-echospool" ]]; then
    printf 'EchoSpool needs skills/echospool/SKILL.md and an executable scripts/herdr-echospool in %s. Set ECHOSPOOL_SOURCE to the checkout.\n' "$source" >&2
    return 1
  fi
  source=$(CDPATH='' cd -- "$source" && pwd -P)
  for skills_root in "$HOME/.claude/skills" "$HOME/.agents/skills"; do
    if [ -L "$skills_root" ]; then
      echo "skip: $skills_root is a directory symlink" >&2
      continue
    fi
    link "$source/skills/echospool" "$skills_root/echospool"
    linked=1
  done
  if [ "$linked" = 0 ]; then
    echo "error: no local skill directory available for EchoSpool" >&2
    return 1
  fi
  link "$source/scripts/herdr-echospool" "$HOME/.local/bin/herdr-echospool"
  if [ -x "$source/scripts/echospool-snapshot" ]; then
    link "$source/scripts/echospool-snapshot" "$HOME/.local/bin/echospool-snapshot"
  else
    echo "warn: no executable scripts/echospool-snapshot in $source" >&2
  fi
}

link_review_tools() {
  local shared_skill="$HOME/.agents/skills/tuicr" name dest
  link "$DOTFILES/.config/nvim/scripts/atlas-notes" "$HOME/.local/bin/atlas-notes"
  link "$DOTFILES/.omp/agent/extensions/atlas-notes.ts" "$HOME/.omp/agent/extensions/atlas-notes.ts"
  link "$DOTFILES/.config/tuicr/config.toml" "$XDG_CONFIG_HOME/tuicr/config.toml"
  link "$DOTFILES/.config/tuicr/themes/terminal-mocha.toml" "$XDG_CONFIG_HOME/tuicr/themes/terminal-mocha.toml"
  link "$DOTFILES/.config/tuicr/themes/Catppuccin Mocha.tmTheme" "$XDG_CONFIG_HOME/tuicr/themes/Catppuccin Mocha.tmTheme"
  link "$DOTFILES/.config/herdr/pickr.toml" "$XDG_CONFIG_HOME/herdr/plugins/config/pickr/config.toml"
  [ "$action" = install ] || return 0
  # Retire only the Clean View links created by this installer.
  for name in clean-view omp-progress.py; do
    dest="$XDG_CONFIG_HOME/herdr/$name"
    if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$DOTFILES/.config/herdr/$name" ]; then
      check_destination "$dest"
      rm "$dest"
      echo "pruned     $dest (retired Clean View link)"
    fi
  done
  if [ -f "$shared_skill/SKILL.md" ] && [ ! -L "$HOME/.claude/skills" ]; then
    link "$shared_skill" "$HOME/.claude/skills/tuicr"
  fi
}

link_ai_workflow() {
  local skills_root
  if [ "$action" = install ]; then
    link_billing_knowledge
    link_omp_skill_sources
    link_optional_skills "$HOME/.omp/skill-sources/livekit" "$HOME/.agents/skills"
    link_private_skills
  fi
  link_children "$DOTFILES/.omp/agent/agents" "$HOME/.omp/agent/agents"
  link "$DOTFILES/.omp/agent/extensions/progress-headings.ts" "$HOME/.omp/agent/extensions/progress-headings.ts"
  for skills_root in "$HOME/.claude/skills" "$HOME/.agents/skills"; do
    # The full install already visits Claude skills through link_children.
    if [ "$skills_root" = "$HOME/.claude/skills" ] && [ "${1:-}" = full ]; then continue; fi
    [ ! -L "$skills_root" ] || continue
    link "$DOTFILES/.claude/skills/file-artifacts" "$skills_root/file-artifacts"
    link "$DOTFILES/.claude/skills/lsp-debug" "$skills_root/lsp-debug"
    link "$DOTFILES/.claude/skills/writing-modes" "$skills_root/writing-modes"
  done
}

if [ "$#" -eq 1 ] && [[ $1 == --status || $1 == --uninstall ]]; then
  action=${1#--}
  echo "repo: $DOTFILES"
elif [ "$#" -gt 0 ]; then
  if [ "$#" -eq 1 ]; then
    case "$1" in
      --echospool) link_echospool; exit 0 ;;
      --omp-agents) link_children "$DOTFILES/.omp/agent/agents" "$HOME/.omp/agent/agents"; exit 0 ;;
      --billing-knowledge) link_billing_knowledge; exit 0 ;;
      --private-skills) link_private_skills; exit 0 ;;
      --ai-workflow) link_ai_workflow; exit 0 ;;
      --review-tools) link_review_tools; exit 0 ;;
    esac
  fi
  echo "Usage: $0 [--status | --uninstall | --omp-agents | --billing-knowledge | --private-skills | --ai-workflow | --review-tools | --echospool]" >&2
  exit 2
fi

# --- Shell (XDG) ---------------------------------------------------------
check_destination "$HOME/.claude/settings.json"
check_destination "$XDG_CONFIG_HOME/zsh"
# ZDOTDIR lives at ~/.config/zsh; ~/.zshenv is just the bootstrap that sets it.
link "$DOTFILES/.zshenv"             "$HOME/.zshenv"
link "$DOTFILES/.config/zsh"         "$XDG_CONFIG_HOME/zsh"
link "$DOTFILES/.config/starship.toml" "$XDG_CONFIG_HOME/starship.toml"

# --- Editor / terminal ---------------------------------------------------
link "$DOTFILES/.config/nvim"        "$XDG_CONFIG_HOME/nvim"
if [[ $OSTYPE == darwin* ]]; then
  link "$DOTFILES/.config/marksman/config.toml" "$HOME/Library/Application Support/marksman/config.toml"
else
  link "$DOTFILES/.config/marksman/config.toml" "$XDG_CONFIG_HOME/marksman/config.toml"
fi
link "$DOTFILES/.config/wezterm"     "$XDG_CONFIG_HOME/wezterm"
link "$DOTFILES/.config/ghostty"     "$XDG_CONFIG_HOME/ghostty"
link "$DOTFILES/.tmux.conf"          "$HOME/.tmux.conf"
# The conf stays at ~/.tmux.conf; only the helper scripts it shells out to are
# XDG. Nothing here is named tmux.conf on purpose — tmux also looks for
# $XDG_CONFIG_HOME/tmux/tmux.conf, and a second config found there would load
# instead of the one above.
link "$DOTFILES/.config/tmux"        "$XDG_CONFIG_HOME/tmux"

# Hammerspoon: link the file, not ~/.hammerspoon itself — Spoons install into
# that directory and would otherwise land in this repo (same trap as .claude).
link "$DOTFILES/.hammerspoon/init.lua" "$HOME/.hammerspoon/init.lua"

# --- Git / CLI -----------------------------------------------------------
link "$DOTFILES/.gitconfig"          "$HOME/.gitconfig"
link "$DOTFILES/.psqlrc"             "$HOME/.psqlrc"

link "$DOTFILES/.claude/CLAUDE.md"      "$HOME/.claude/CLAUDE.md"
link_children "$DOTFILES/.claude/agents" "$HOME/.claude/agents"
link_children "$DOTFILES/.claude/skills" "$HOME/.claude/skills"
link_children "$DOTFILES/.claude/rules"  "$HOME/.claude/rules"    # path-scoped, load with matching files
link_children "$DOTFILES/.claude/hooks"  "$HOME/.claude/hooks"    # scripts settings.json's hooks call

# --- herdr + omp -----------------------------------------------------------
# Both directories are mostly runtime state (logs, sockets, session and
# credential databases), so only the authored config files are linked, one at
# a time. omp rewrites config.yml itself (/settings, omp config set), so
# changes write through into this repo — review the
# diff before committing. The herdr<->omp bridge in ~/.omp/agent/extensions is
# herdr-managed (herdr integration install omp) and stays local.
link "$DOTFILES/.config/herdr/config.toml" "$XDG_CONFIG_HOME/herdr/config.toml"
link_review_tools
for f in config.yml mcp.json AGENTS.md lsp.json dap.json; do
  link "$DOTFILES/.omp/agent/$f" "$HOME/.omp/agent/$f"
done
link_children "$DOTFILES/.omp/agent/rules" "$HOME/.omp/agent/rules"
link_ai_workflow full

if [ "$action" != install ]; then
  if [ "$action" = uninstall ]; then
    echo "removed $found symlink(s)."
    if [ -f "$HOME/.claude/settings.json" ]; then
      echo "Kept ~/.claude/settings.json. Check its hook paths before starting Claude Code."
    fi
  elif [ "$found" -eq 0 ]; then
    echo "  (no links into this repo found)"
  fi
  exit 0
fi

# Git identity files (untracked, seeded once, never symlinked). .gitconfig
# selects between them by directory, so a work machine never has to remember to
# override anything: repos under ~/dev get the work address, ~/dev/notjrbauer/
# carves personal back out, everything else falls back to .gitconfig's [user].
# The work address is a placeholder here on purpose — this repo is public — and
# it is seeded COMMENTED OUT: a live placeholder was the identity every commit
# under ~/dev got until someone noticed (git config --show-origin user.email).
seed() {
  local path="$1" body="$2"
  # A broken link may point at an unmounted or temporarily absent local file.
  if [ -e "$path" ] || [ -L "$path" ]; then return 0; fi
  printf '%s\n' "$body" > "$path"
  echo "seeded     $path"
}

seed "$HOME/.gitconfig.work" '; Work identity (untracked). Applied to every repo under ~/dev.
; Uncomment and fill in. Until then git falls back to [user] in .gitconfig
; rather than committing under a placeholder address.
;[user]
;	name = john b
;	email = you@company.example'

seed "$HOME/.gitconfig.personal" '; Personal identity (untracked). Applied to repos under ~/dev/notjrbauer/,
; which sits inside the work tree and so needs to override it.
[user]
	name = john b
	email = notjrbauer@gmail.com'

seed "$HOME/.gitconfig.local" '; Machine-local git overrides (untracked). Identity comes from
; ~/.gitconfig.work and ~/.gitconfig.personal, selected by directory in
; .gitconfig — keep this for things that are genuinely per-machine, like
; signing keys or credential helpers.'

# --- tmux local overrides -------------------------------------------------
# Sourced last by .tmux.conf (`source-file -q`), so it wins over everything
# above it. Same reason as the git and shell files: .tmux.conf is a symlink
# into a public repo. Override the macOS clipboard command here on Linux.
seed "$HOME/.tmux.conf.local" '# Machine-local tmux overrides (untracked), sourced last by ~/.tmux.conf.
# Reload with prefix r. Examples:
#   set -g status-position bottom
#   set -s copy-command "wl-copy"   # Wayland, both y and D'

# --- Shell secrets --------------------------------------------------------
# Sourced by $ZDOTDIR/.zshenv. Deliberately in $HOME and not ~/.config/zsh —
# that path is a symlink to this repo, so a secrets file there would sit in a
# public tree. 600 because it holds tokens.
# shellcheck disable=SC2016 # The example is written literally into the seed file.
seed "$HOME/.zshenv.local" '# Machine-local shell env (untracked) — sourced by $ZDOTDIR/.zshenv.
# Secrets and per-machine vars only. Never commit this file; it is not in the
# repo, and must not be moved into ~/.config/zsh (that is a symlink to it).

# GitHub PAT for Homebrew. Required — not just a rate-limit nicety — by the
# livekit/nebula formula, which pulls release assets from a private repo via a
# custom download strategy that raises if this is unset. Needs `repo` scope.
# export HOMEBREW_GITHUB_API_TOKEN=ghp_xxx'
if [ -f "$HOME/.zshenv.local" ] && [ ! -L "$HOME/.zshenv.local" ]; then
  chmod 600 "$HOME/.zshenv.local" \
    || echo "warn: could not chmod 600 ~/.zshenv.local (owned by someone else?) — it holds tokens"
fi

# --- Agent log drop -------------------------------------------------------
# ~/.claude/CLAUDE.md and the tmux-panes skill both tell agents to tee long
# command output here instead of pasting it into the transcript, and .tmux.conf
# binds prefix g to page it. Nothing created it, so on a fresh machine the
# first `tee ~/.cache/agent-logs/x.log` failed and prefix g just said "no agent
# logs yet" forever.
check_destination "$HOME/.cache/agent-logs/"
mkdir -p "$HOME/.cache/agent-logs" && echo "ensured    $HOME/.cache/agent-logs"

# --- Git hooks ------------------------------------------------------------
# .githooks/pre-commit blocks staged credentials. Only wired if nothing else
# owns core.hooksPath, so a different hooks setup here is never clobbered.
# Reversible with: git config --unset core.hooksPath
chmod +x "$DOTFILES/.githooks/pre-commit" 2>/dev/null || true
if [ "$(git -C "$DOTFILES" rev-parse --show-toplevel 2>/dev/null)" = "$DOTFILES" ]; then
  if existing=$(git -C "$DOTFILES" config --get core.hooksPath); then
    if [ "$existing" != ".githooks" ]; then
      echo "skip: core.hooksPath is already '$existing' — leaving it alone"
    fi
  elif [ "$?" -eq 1 ]; then
    git -C "$DOTFILES" config --local core.hooksPath .githooks
    echo "wired      core.hooksPath -> .githooks"
  else
    echo "error: could not read core.hooksPath" >&2
    exit 1
  fi
else
  echo "skip: $DOTFILES is not a git checkout — hooks not wired"   # a tarball; set -e would have aborted here
fi

# --- Codex ---------------------------------------------------------------
# The rest of config.toml is machine-local, including the trusted projects.
(
  umask 077
  codex_home="${CODEX_HOME:-$HOME/.codex}"
  if [ ! -L "$codex_home" ]; then
    check_destination "$codex_home/config.toml"
    mkdir -p "$codex_home"
    seed "$codex_home/config.toml" '[tui]
vim_mode_default = true'
  fi
)

# --- Claude Code ---------------------------------------------------------
# Portable config only (see .claude/README.md). Runtime state — transcripts,
# caches, credentials, plugins — stays local in ~/.claude and is never tracked.
# agents/ and skills/ are linked per entry, not as whole directories, so that
# anything installed into them later stays on this machine instead of landing
# in a public repo (see link_children).
seed_claude_settings() (
  local dest="$HOME/.claude/settings.json" legacy="$DOTFILES/.claude/settings.json"
  local src="$DOTFILES/.claude/settings.template.json" tmp
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$legacy" ]; then
    # Preserve the contents if the previous installer target is still readable.
    [ ! -e "$dest" ] || src="$dest"
  elif [ -e "$dest" ] || [ -L "$dest" ]; then
    return 0
  fi

  # Stage a private, complete file before replacing our link or seeding a fresh install.
  tmp=$(mktemp "$HOME/.claude/.settings.XXXXXX")
  trap 'rm -f "$tmp"' EXIT
  cat "$src" > "$tmp"
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$legacy" ]; then
    mv -f "$tmp" "$dest"
  else
    mv -n "$tmp" "$dest"
  fi
  [ -e "$tmp" ] || echo "seeded     $dest"
)

seed_claude_settings
chmod +x "$DOTFILES"/.claude/hooks/*.sh 2>/dev/null || true
# A subagent or skill with bad frontmatter is skipped silently by Claude Code,
# and `claude plugin validate` only understands plugin/marketplace manifests —
# so check the frontmatter ourselves: a closed --- block with a non-empty name
# and description, and a skill's name matching its directory. Non-fatal, so a
# bad file cannot stop the links above from landing.
check_frontmatter() {
  local file="$1" want_name="$2"
  awk -v f="${file#"$DOTFILES"/}" -v want="$want_name" '
    function warn(msg) { print "warn: " f ": " msg; bad = 1 }
    NR == 1 { if (!/^---[ \t]*$/) { warn("no YAML frontmatter (first line is not ---)"); exit } next }
    /^---[ \t]*$/ { closed = 1; exit }
    # a folded description ("description: >-") counts once an indented line
    # with content follows; hitting a top-level key first means it was empty
    indesc && /[^ \t]/ { desc = ($0 ~ /^[ \t]/); indesc = 0 }
    /^name:/ { name = $0; sub(/^name:[ \t]*/, "", name); sub(/[ \t]+$/, "", name) }
    /^description:/ {
      d = $0; sub(/^description:[ \t]*/, "", d)
      if (d == "" || d ~ /^[>|][+-]?[ \t]*$/) indesc = 1; else desc = 1
    }
    END {
      if (!bad) {
        if (!closed) warn("unterminated frontmatter (no closing ---)")
        if (name == "") warn("missing or empty name")
        else if (want != "" && name != want) warn("name \"" name "\" does not match \"" want "\"")
        if (!desc) warn("missing or empty description")
      }
      exit bad
    }' "$file" >&2
}
frontmatter_ok=1
for f in "$DOTFILES"/.claude/agents/*.md; do
  [ -e "$f" ] || continue # unmatched glob
  case "$(basename "$f")" in README.md) continue ;; esac
  check_frontmatter "$f" "" || frontmatter_ok=0
done
for d in "$DOTFILES"/.claude/skills/*/; do
  [ -d "$d" ] || continue # unmatched glob
  d="${d%/}"
  if [ -f "$d/SKILL.md" ]; then
    check_frontmatter "$d/SKILL.md" "$(basename "$d")" || frontmatter_ok=0
  else
    echo "warn: ${d#"$DOTFILES"/} has no SKILL.md — Claude Code will not see it" >&2
    frontmatter_ok=0
  fi
done
[ "$frontmatter_ok" -eq 1 ] || echo "warn: some agents/skills have frontmatter problems (see above) — Claude Code skips those silently" >&2

echo ""
echo "Done. Start a new shell (or run: exec zsh -l) to pick up the changes."
