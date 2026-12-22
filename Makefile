# Dotfiles — bootstrap + symlink management.
#
#   make bootstrap   FRESH MACHINE: CLT + Homebrew + brew bundle + links + node + nvim
#   make install     symlink everything into $HOME / $XDG_CONFIG_HOME (idempotent)
#   make uninstall   remove only the symlinks that point back into this repo
#   make relink      uninstall + install (repoint after moving the repo)
#   make status      show which of this repo's links are live / stale
#   make help        this list
#
# `bootstrap` delegates to ./bootstrap.sh, `install` to ./install.sh (the
# source of truth for what links where). Scan only direct entries in install
# directories. Walking $HOME/*/* also removes manual links such as ~/dev/CLAUDE.md
# that install.sh cannot recreate.

DOTFILES := $(patsubst %/,%,$(dir $(realpath $(lastword $(MAKEFILE_LIST)))))
XDG      := $(if $(XDG_CONFIG_HOME),$(XDG_CONFIG_HOME),$(HOME)/.config)
ROOTS    := "$(XDG)" "$(XDG)/herdr" "$(XDG)/herdr/plugins/config/pickr" "$(XDG)/tuicr" "$(XDG)/tuicr/themes"
ROOTS    += "$(HOME)/.claude" "$(HOME)/.claude"/{agents,hooks,rules,skills} "$(HOME)/.agents/skills"
ROOTS    += "$(HOME)/.omp/agent" "$(HOME)/.omp/agent"/{agents,extensions,rules} "$(HOME)/.hammerspoon" "$(HOME)/.local/bin"
SHELL    := /bin/bash

.DEFAULT_GOAL := help

.PHONY: bootstrap install macos uninstall relink status help

bootstrap: ## Fresh machine: CLT + Homebrew + brew bundle + symlinks + node + nvim
	@./bootstrap.sh

install: ## Symlink dotfiles into place (safe to re-run)
	@./install.sh

macos: ## Apply macOS defaults (key repeat, Finder, Dock) — explicit, no sudo
	@./macos.sh

relink: uninstall ## Repoint links (e.g. after moving the repo)
	@./install.sh

uninstall: ## Remove only symlinks pointing back into this repo
status: ## Show live / stale links that reference this repo
uninstall status:
	@set -e; links=("$(HOME)"/.*); \
	for root in $(ROOTS); do \
	  [ -d "$$root" ] && [ ! -L "$$root" ] || continue; \
	  links+=("$$root"/*); \
	done; \
	echo "repo: $(DOTFILES)"; found=0; \
	for l in "$${links[@]}"; do \
	  [ -L "$$l" ] || continue; \
	  case "$$l" in *.bak.*) continue ;; esac; \
	  tgt="$$(readlink "$$l")"; \
	  [[ "$$tgt" == "$(DOTFILES)"/* ]] || continue; \
	  if [ "$@" = uninstall ]; then \
	    [ "$$l" != "$(HOME)/.claude/settings.json" ] || continue; \
	    rm -v "$$l"; \
	  elif [ -e "$$l" ]; then echo "  ok    $$l -> $$tgt"; \
	  else echo "  STALE $$l -> $$tgt"; fi; \
	  found=$$((found+1)); \
	done; \
	if [ "$@" = uninstall ]; then echo "removed $$found symlink(s)."; \
	elif [ "$$found" -eq 0 ]; then echo "  (no links into this repo found)"; fi

help: ## Show this help
	@grep -E '^[a-z].*:.*## ' $(MAKEFILE_LIST) \
	  | sed -E 's/:.*## /\t/' \
	  | awk -F'\t' '{printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'
