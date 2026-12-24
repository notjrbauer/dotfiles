#!/usr/bin/env bash
# bootstrap.sh — take a FRESH machine to a working environment in one command.
#
#   git clone <this-repo> && cd dotfiles && ./bootstrap.sh
#
# Order matters:
#   1. Xcode Command Line Tools   (git/cc — cloning usually triggered this already)
#   2. Homebrew                   (installed if missing, arch-aware)
#   3. brew bundle                (Brewfile, skips upgrades)
#   4. ./install.sh               (symlinks; seeds ~/.gitconfig.*, ~/.zshenv.local)
#   5. Node LTS via fnm           (nothing else installs an actual node)
#   6. tree-sitter CLI fallback and zsh completions
#   7. Login shell                (brew zsh; macOS ships an older one at /bin/zsh)
#   8. Neovim nightly             (the supported build for init.lua)
#   9. herdr + omp                (vendor install scripts; neither is in brew's core tap)
#  10. eng-mode                   (omp plugin, cloned to ~/eng-mode and linked)
#
# Idempotent: every step checks before it acts; safe to re-run after a partial
# failure. Fix the reported dependency and run it again.
set -euo pipefail
unset CDPATH

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

if [[ "$(uname)" != "Darwin" ]]; then
  echo "==> non-macOS: linking dotfiles only (install packages via your distro)"
  "$DOTFILES/install.sh"
  exit 0
fi

# --- 1. Xcode Command Line Tools ------------------------------------------
if ! xcode-select -p >/dev/null 2>&1; then
  echo "==> installing Xcode Command Line Tools (accept the GUI prompt)…"
  xcode-select --install 2>/dev/null || true
  until xcode-select -p >/dev/null 2>&1; do sleep 10; done
fi

# --- 2. Homebrew -----------------------------------------------------------
if [[ ! -x /opt/homebrew/bin/brew && ! -x /usr/local/bin/brew ]]; then
  echo "==> installing Homebrew…"
  installer=$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh) || {
    echo "error: could not download the Homebrew installer" >&2
    exit 1
  }
  /bin/bash -c "$installer"
  unset installer
fi
if [[ -x /opt/homebrew/bin/brew ]]; then
  brew_prefix=/opt/homebrew
elif [[ -x /usr/local/bin/brew ]]; then
  brew_prefix=/usr/local
else
  echo "error: Homebrew installation did not produce a brew executable" >&2
  exit 1
fi
brew_env=$("$brew_prefix/bin/brew" shellenv)
eval "$brew_env"

# --- 3. Packages -----------------------------------------------------------
# Tap trust is declared in the Brewfile itself (`trusted:`), not with `brew
# trust` calls here — see the comment at the top of that file for why the
# declarative form is the correct one for URL taps.
#
# The nebula formula hard-requires HOMEBREW_GITHUB_API_TOKEN — it pulls release
# assets from a private repo and raises without it. That token lives in
# ~/.zshenv.local, which only shells source, so read it out here or lkctl/nebula
# are the one thing a fresh bootstrap can't install.
#
# Read, not source: that file belongs to zsh, and a zsh-ism in it (path=(…),
# typeset -U, a glob qualifier) is a bash syntax error, while `set -u` makes any
# unset reference in it fatal — either would abort this whole script before a
# single package installs, and a stray `exit` in it would end the run reporting
# success. A throwaway zsh contains that, and keeps every other secret in the
# file out of brew's environment.
if [[ -z "${HOMEBREW_GITHUB_API_TOKEN:-}" && -f "$HOME/.zshenv.local" ]]; then
  token="$(zsh -fc '. "$HOME/.zshenv.local" >/dev/null 2>&1
                    print -rn -- "${HOMEBREW_GITHUB_API_TOKEN-}"' 2>/dev/null)" || token=""
  [[ -n "$token" ]] && export HOMEBREW_GITHUB_API_TOKEN="$token"
  unset token
fi
if [[ -z "${HOMEBREW_GITHUB_API_TOKEN:-}" ]]; then
  echo "warn: HOMEBREW_GITHUB_API_TOKEN unset — livekit/{lkctl,nebula} will fail."
  echo "      Step 4 creates ~/.zshenv.local; put the token there (needs \`repo\`"
  echo "      scope) and re-run ./bootstrap.sh."
fi

# Don't let one failing entry abort the rest — everything else still installs and
# a re-run picks up the remainder. On a fresh machine the expected failure is
# livekit/{lkctl,nebula} for want of the token above.
echo "==> brew bundle…"
if ! brew bundle --file="$DOTFILES/Brewfile" --no-upgrade; then
  echo "warn: brew bundle had failures — most likely livekit/{lkctl,nebula}"
  echo "      without HOMEBREW_GITHUB_API_TOKEN. Fix, then re-run:"
  echo "      brew bundle --file=$DOTFILES/Brewfile"
fi

# --- 4. Symlinks (+ seeded identity/secret files, git hooks) ---------------
"$DOTFILES/install.sh"

# --- 5. Node LTS via fnm ---------------------------------------------------
# fnm alone ships no node; install one or node/npm stay command-not-found.
if command -v fnm >/dev/null 2>&1; then
  if ! fnm ls 2>/dev/null | grep -Ev 'system$|^$' >/dev/null; then
    echo "==> fnm: installing Node LTS…"
    fnm install --lts
    fnm default lts-latest
  fi
  eval "$(fnm env)"   # node/npm for any later step in THIS script
fi

# --- 6. Tree-sitter CLI ---------------------------------------------------
# The Brewfile installs tree-sitter-cli. Fall back to cargo after a partial bundle.
# Match .zprofile even before the first login. Prefer existing toolchains.
export PATH="$HOME/.cargo/bin:$PATH:$brew_prefix/opt/rustup/bin"
if ! command -v tree-sitter >/dev/null 2>&1; then
  if command -v cargo >/dev/null 2>&1; then
    echo "==> cargo: installing tree-sitter-cli (compiles; takes a few minutes)…"
    cargo install --locked tree-sitter-cli \
      || echo "warn: tree-sitter-cli install failed — :TSInstall will not work"
  else
    echo "warn: tree-sitter missing — run brew install tree-sitter-cli"
  fi
fi

# --- 6b. zsh completions no package ships usably --------------------------
# $ZDOTDIR/.zshrc puts this dir on fpath. zsh's bundled _go completes gccgo,
# never `go`; rustup and uv generate theirs on demand. Regenerated every run
# — they are cheap and track the installed versions.
comp="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/site-functions"
mkdir -p "$comp"
write_completion() {
  local name="$1" tmp
  shift
  command -v "$1" >/dev/null 2>&1 || return 0
  # compinit scans _* files, including partial output left by interrupted runs.
  tmp=$(mktemp "$comp/.$name.XXXXXX")
  if "$@" > "$tmp" && [[ -s "$tmp" ]]; then
    mv "$tmp" "$comp/_$name"
  else
    rm -f "$tmp"
    echo "warn: could not generate $name completions"
  fi
}
write_completion cargo rustup completions zsh cargo
write_completion uv uv generate-shell-completion zsh
if command -v go >/dev/null 2>&1 && [[ ! -f "$comp/_golang" ]]; then
  write_completion golang curl -fsSL https://raw.githubusercontent.com/zsh-users/zsh-completions/ab1ad0d69c1adede644cb15747314e95e66ca2cf/src/_golang
fi

# --- 7. Login shell --------------------------------------------------------
# The Brewfile installs a newer zsh than the one macOS ships, but installing it
# doesn't make it your shell: every terminal launches $SHELL, which stays
# /bin/zsh until chsh says otherwise. chpass(1) only accepts shells listed in
# /etc/shells, so the brew path has to be registered there first. Both steps
# need root and will prompt for your password; skipped non-interactively.
BREW_ZSH="$brew_prefix/bin/zsh"
if [[ -x "$BREW_ZSH" && -t 0 ]]; then
  if ! grep -qxF "$BREW_ZSH" /etc/shells; then
    echo "==> registering $BREW_ZSH in /etc/shells (needs sudo)…"
    echo "$BREW_ZSH" | sudo tee -a /etc/shells >/dev/null \
      || echo "warn: could not write /etc/shells — login shell unchanged"
  fi
  if ! current_shell=$(dscl . -read "/Users/$USER" UserShell 2>/dev/null | awk '{print $2}') || [[ -z $current_shell ]]; then
    echo "warn: could not read current login shell — leaving it unchanged"
  elif [[ "$current_shell" != "$BREW_ZSH" ]] && grep -qxF "$BREW_ZSH" /etc/shells; then
    echo "==> setting login shell to ${BREW_ZSH}…"
    chsh -s "$BREW_ZSH" || echo "warn: chsh failed — run it by hand"
  fi
elif [[ -x "$BREW_ZSH" ]]; then
  echo "skip: changing the login shell requires an interactive terminal"
fi

# --- 8. Neovim nightly -----------------------------------------------------
# Older stable installs also owned ~/.local/bin/nvim. Restore the nightly
# default there, leaving unrelated executables and custom installs alone.
if [[ ! -x "$HOME/.local/bin/nvim" || "$HOME/.local/bin/nvim" -ef "$HOME/.local/nvim-stable/bin/nvim" ]]; then
  echo "==> installing Neovim nightly…"
  "$DOTFILES/.config/nvim/scripts/install-nvim-nightly.sh" nightly \
    || echo "warn: nvim nightly install failed — brew's stable nvim (if any) is the fallback"
fi

# --- 9. herdr + omp ---------------------------------------------------------
# Both ship their own installer and land in ~/.local/bin (already on PATH via
# .zprofile). Upgrades are `herdr update` / `omp update`, not brew.
#   https://herdr.dev/tui/docs/install/   https://omp.sh/docs/quickstart
# A failed download must never feed a partial script to the shell.
run_vendor_installer() (
  local script
  script=$(mktemp) || exit 1
  trap 'rm -f "$script"' EXIT
  curl -fsSL "$1" > "$script" && sh < "$script"
)

export PATH="$HOME/.local/bin:$PATH"
if ! command -v herdr >/dev/null 2>&1; then
  echo "==> installing herdr…"
  run_vendor_installer https://herdr.dev/install.sh \
    || echo "warn: herdr install failed — https://herdr.dev/tui/docs/install/"
fi
if ! command -v omp >/dev/null 2>&1; then
  echo "==> installing omp…"
  run_vendor_installer https://omp.sh/install \
    || echo "warn: omp install failed — https://omp.sh/docs/quickstart"
fi
# The herdr<->omp bridge: writes ~/.omp/agent/extensions/herdr-omp-agent-state.ts
# (herdr-managed, never tracked) so herdr's sidebar sees omp's state.
if command -v herdr >/dev/null 2>&1 && command -v omp >/dev/null 2>&1; then
  herdr integration install omp >/dev/null 2>&1 \
    && echo "==> herdr: omp integration installed" \
    || echo "warn: herdr integration install omp failed — rerun after a new shell"
fi
write_completion omp omp completions zsh
write_completion herdr herdr completion zsh

# --- 10. eng-mode (omp plugin) ---------------------------------------------
# Eng Mode is used from a local clone, not the upstream package: the clone
# carries local commits on top of ajoslin/eng-mode, omp's plugin dir symlinks
# to it (omp plugin link), and ~/.omp/agent/AGENTS.md runs scripts from it
# by path. ENG_MODE_REPO is the fork that holds those commits.
ENG_MODE_REPO="${ENG_MODE_REPO:-git@github.com:notjrbauer/eng-mode.git}"
ENG_MODE_BRANCH="${ENG_MODE_BRANCH:-local/main}"   # fork's main mirrors upstream; the local commits live here
ENG_MODE_DIR="$HOME/eng-mode"
if [[ ! -d "$ENG_MODE_DIR/.git" ]]; then
  echo "==> cloning eng-mode ($ENG_MODE_BRANCH) into ${ENG_MODE_DIR}…"
  git clone --branch "$ENG_MODE_BRANCH" "$ENG_MODE_REPO" "$ENG_MODE_DIR" \
    || echo "warn: eng-mode clone failed — set ENG_MODE_REPO to a fork you can read"
fi
if [[ -d "$ENG_MODE_DIR/.git" ]] && command -v omp >/dev/null 2>&1; then
  if ! command -v bun >/dev/null 2>&1; then
    echo "warn: eng-mode needs Bun (brew install bun)"
  elif (cd "$ENG_MODE_DIR" && bun install --frozen-lockfile >/dev/null); then
    if plugin_path=$(omp plugin list --json | jq -r '.npm[] | select(.name == "@eng/eng-mode") | .path'); then
      if [[ ! "$plugin_path" -ef "$ENG_MODE_DIR" ]]; then
        omp plugin link "$ENG_MODE_DIR" || echo "warn: could not link eng-mode from $ENG_MODE_DIR"
      fi
    else
      echo "warn: could not inspect the OMP plugin registry"
    fi
  else
    echo "warn: bun install in $ENG_MODE_DIR failed"
  fi
fi

echo ""
echo "Done. Next steps:"
echo "  exec zsh -l                         # new shell: starship, PATH, plugins"
echo "  claude auth login                   # one-time Claude Code auth"
echo "  make macos                          # optional: macOS defaults (key repeat, Finder…)"
echo "  open -a Hammerspoon                 # then grant Accessibility for window hotkeys"
echo "  make -C .config/nvim servers        # optional: LSP servers (gopls, ruff, …)"
echo "  omp                                 # then run setup-eng-mode in each repo (see ~/eng-mode/README.md)"
