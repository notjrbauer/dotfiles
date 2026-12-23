# Dotfiles — bootstrap + symlink management.
#
#   make bootstrap   FRESH MACHINE: CLT + Homebrew + brew bundle + links + node + nvim
#   make install     symlink everything into $HOME / $XDG_CONFIG_HOME (idempotent)
#   make uninstall   remove only the symlinks that point back into this repo
#   make relink      uninstall + install in the current checkout
#   make status      show which of this repo's links are live / stale
#   make help        this list
#
# `bootstrap` delegates to ./bootstrap.sh, `install` to ./install.sh (the
# source of truth for what links where).
# Apple's Make can prepend whitespace to this list.
export DOTFILES_MAKEFILE := $(strip $(MAKEFILE_LIST))
SHELL := /bin/bash
ROOT = "$$(dirname "$$DOTFILES_MAKEFILE")"

.DEFAULT_GOAL := help

.PHONY: bootstrap install macos uninstall relink status test test-tmux help

bootstrap: ## Fresh machine: CLT + Homebrew + brew bundle + symlinks + node + nvim
	@$(ROOT)/bootstrap.sh

install: ## Symlink dotfiles into place (safe to re-run)
	@$(ROOT)/install.sh

test: ## Check both installers in disposable homes and repositories
	@bash $(ROOT)/tests/install.sh

test-tmux: ## Exercise autosave and restore on private tmux sockets
	@env -i PATH="$$PATH" TERM=xterm-256color /bin/bash $(ROOT)/tests/tmux.sh

macos: ## Apply macOS defaults (key repeat, Finder, Dock) — explicit, no sudo
	@$(ROOT)/macos.sh

relink: uninstall ## Recreate links to this checkout
	@$(ROOT)/install.sh

uninstall: ## Remove managed symlinks to this checkout
status: ## Show live / stale links that reference this repo
uninstall status:
	@$(ROOT)/install.sh --$@

help: ## Show this help
	@grep -E '^[a-z].*:.*## ' "$$DOTFILES_MAKEFILE" \
	  | sed -E 's/:.*## /\t/' \
	  | awk -F'\t' '{printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'
