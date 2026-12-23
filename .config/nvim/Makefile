.PHONY: clean install nightly stable upgrade plugins plugins-update plugins-restore plugins-reinstall servers fmt fmt-check reset test help bench bench-save bench-compare bench-reset bench-noplugins bench-vs bench-clean wezterm debug

# Benchmark directory
BENCH_DIR := ./.benchmarks

# Neovim nightly installer (no Homebrew): downloads the release tarball,
# extracts it under ~/.local/nvim-<channel>, and symlinks ~/.local/bin/nvim
# (which .zprofile puts ahead of the brew prefix on PATH).
NVIM_INSTALL := ./scripts/install-nvim-nightly.sh

# Display available commands
help:
	@echo "Available commands:"
	@echo "  make clean           - 🧹 Clear generated Lua and Catppuccin caches"
	@echo "  make install         - ⬇️  Install Neovim Nightly (download + symlink)"
	@echo "  make stable          - ⬇️  Install the optional nvim-stable binary alongside nightly"
	@echo "  make upgrade         - ⬆️  Re-download the latest Neovim Nightly"
	@echo "  make plugins         - 📦 Install/sync plugins (fetch missing only)"
	@echo "  make plugins-update  - 📦 Update plugins to latest & rewrite the lockfile"
	@echo "  make plugins-restore - ⏪ Reset plugins to the revisions in the lockfile"
	@echo "  make plugins-reinstall - 📦 Wipe & re-fetch the vim.pack tree (keeps state)"
	@echo "  make servers         - 🔧 Install the LSP servers this config expects (PATH)"
	@echo "  make fmt             - 🎨 Format the Lua in this dir with stylua"
	@echo "  make fmt-check       - 🎨 Check stylua formatting without writing"
	@echo "  make reset           - ♻️  Clean and then reinstall Neovim"
	@echo "  make test            - 🧪 Smoke-test: version, headless load, checkhealth"
	@echo "  make bench           - ⏱️  Run startup time benchmark"
	@echo "  make bench-save      - 💾 Save benchmark with timestamp"
	@echo "  make bench-compare   - 📊 Compare two saved benchmarks"
	@echo "  make bench-reset     - 🔄 Benchmark before/after downloading nightly and resetting caches"
	@echo "  make bench-noplugins - 🚀 Benchmark without plugins (--clean)"
	@echo "  make bench-vs        - ⚔️  Compare with/without plugins"
	@echo "  make bench-clean     - ♻️  Clean bench directory"
	@echo "  make wezterm         - ♻️  Upgrade WezTerm nightly"
	@echo "  make debug           - 🆘  Edit init.lua in a clean Neovim"
	@echo "  make help            - 🆘  Show this help message"

# Atlas keeps review worktrees in the cache and notes in the data directory.
# Leave both intact, along with undo history, swap files and installed plugins.
clean:
	@echo "🧹 Clearing Lua and Catppuccin caches..."
	@cache="$${XDG_CACHE_HOME:-$${HOME:?}/.cache}/$${NVIM_APPNAME:-nvim}"; \
	  rm -rf -- "$$cache/luac" "$$cache/catppuccin"

install nightly:
	@echo "⬇️  Installing Neovim Nightly..."
	$(NVIM_INSTALL) nightly
	@echo "✅ Neovim Nightly installed."

stable:
	@echo "⬇️  Installing Neovim stable..."
	$(NVIM_INSTALL) stable
	@echo "✅ Neovim stable installed."

# Re-download the latest nightly in place (same as install; kept for `reset`).
upgrade:
	@echo "⬆️  Upgrading Neovim Nightly..."
	$(NVIM_INSTALL) nightly
	@echo "✅ Neovim Nightly upgraded."

# nvim-treesitter's install()/update() are async; init.lua parks the task in
# _G.ts_pending so a headless run can block on it instead of letting +qa kill a
# parser build halfway (the next interactive start would just schedule it again).
# Neovim can exit 0 after a Lua error. Stop before an update on a broken
# config and check again after executing the plugin command.
CHECK_ERRORS = '+if !empty(v:errmsg) | cquit 1 | endif'
TS_WAIT = if _G.ts_pending then \
  local ok, result = _G.ts_pending:pwait(300000); \
  _G.ts_pending = nil; \
  if not ok or not result then print(result or 'Parser installation failed'); vim.cmd('cquit 1') end end

CHECK_SYNC = $(CHECK_ERRORS) "+lua $(TS_WAIT)" $(CHECK_ERRORS)
SYNC = nvim --headless $(CHECK_SYNC)

plugins:
	@echo "📦 Installing Plugins..."
	$(SYNC) +qa
	@echo "✅ Plugins installed."

# Update every plugin to the newest revision matching its spec's `version`, then
# rewrite the lockfile ('packlockfile' — ./nvim-pack-lock.json, tracked in this
# repo). Named plugins-* rather than `update` because `upgrade` above already
# means "re-download Neovim itself".
#   force=true skips the confirmation buffer that <leader>pu opens interactively
#   and makes the lock rewrite unconditional. It still blocks to completion
#   (run_list waits on the async join), so +qa can't truncate the work.
# Commit the resulting lockfile diff along with the update.
plugins-update:
	@echo "📦 Updating plugins (rewrites nvim-pack-lock.json)…"
	$(SYNC) "+lua vim.pack.update(nil, { force = true })" $(CHECK_SYNC) +qa
	@echo "✅ Plugins updated. Review: git diff -- .config/nvim/nvim-pack-lock.json"

# Back out a bad update: re-checkout every plugin at the revision recorded in the
# lockfile. target='lockfile' ignores each spec's `version`, so this is a revert,
# not an update — pair it with `git checkout` on the lockfile to go further back.
plugins-restore:
	@echo "⏪ Restoring plugins to lockfile revisions…"
	$(SYNC) "+lua vim.pack.update(nil, { force = true, target = 'lockfile' })" $(CHECK_SYNC) +qa
	@echo "✅ Plugins restored to nvim-pack-lock.json."

# Force a clean re-fetch of every vim.pack plugin. Removes ONLY the pack tree
# for the active profile so shada and state survive. The next
# headless start re-runs vim.pack.add and clones each spec fresh. Use when a
# plugin checkout is corrupt or you want a known-good tree.
plugins-reinstall:
	@echo "📦 Reinstalling plugins (vim.pack tree only)…"
	@data=$$(nvim -u NONE --headless -i NONE "+lua io.write(vim.fn.stdpath('data'))" +qa) && \
	  test -n "$$data" && rm -rf -- "$$data/site/pack/core"
	$(SYNC) +qa
	@echo "✅ Plugins reinstalled (state and cache untouched)."

# Install the LSP servers this config expects onto your PATH — the replacement
# for mason's ensure_installed now that mason is gone. nvim-lspconfig resolves
# each server from PATH and native vim.lsp.enable() enables them. Re-run to
# upgrade where the underlying tool supports it.
#   clangd ships with the Xcode Command Line Tools. init.lua also detects Homebrew LLVM.
#   zls must match your Zig version; brew's zls tracks recent Zig releases.
servers:
	@echo "🔧 Installing LSP servers…"
	brew install gopls lua-language-server marksman typescript zls
	rustup component add rust-analyzer
	uv tool install --upgrade ruff
	npm install -g pyright
	@echo "✅ Servers installed. Keep the Homebrew, Cargo, uv and npm bin directories on PATH."

# Format this config's Lua with stylua, which reads the repo-root .stylua.toml.
# conform runs the same binary on save (formatters_by_ft.lua), so these agree.
# --search-parent-directories is REQUIRED: stylua only looks for .stylua.toml in
# the cwd by default, and this config lives two levels below the repo root that
# holds it. Without the flag stylua silently falls back to its own defaults and
# reindents the whole file with tabs.
fmt:
	@echo "🎨 Formatting Lua with stylua…"
	stylua --search-parent-directories .
	@echo "✅ Formatted."

fmt-check:
	@echo "🎨 Checking stylua formatting…"
	stylua --search-parent-directories --check .
	@echo "✅ Formatting is clean."

# Smoke-test the install: binary present, config loads headlessly (bootstraps
# missing plugins on first run), then a full checkhealth with a summary of any
# ERROR/WARNING lines.
test:
	@echo "🧪 Neovim smoke test"
	@command -v nvim >/dev/null 2>&1 || { echo "❌ nvim not found on PATH — run 'make install'"; exit 1; }
	@nvim --version | head -1
	@echo "→ loading config headlessly (installs missing plugins on first run)…"
	@# Neovim can exit 0 after a Lua error. Allow parser install progress on
	@# stderr, but keep warnings, errors and nonzero exits visible.
	@err=$$($(SYNC) +qa 2>&1 >/dev/null) || { printf '%s\n' "$$err"; exit 1; }; \
	  printf '%s\n' "$$err" | awk '/^\[nvim-treesitter\/install\/[^]]+\]: / {next} NF {print; failed=1} END {exit failed}' || exit 1; \
	  echo "init.lua loaded: ok"
	@echo "→ checking filetypes, keymaps and jumps…"
	@nvim --headless -n -i NONE '+luafile scripts/test.lua' $(CHECK_ERRORS) +qa!
	@echo "→ running :checkhealth …"
	@# Nightly sets the checkhealth filetype once the asynchronous checks finish.
	@set -e; report=$$(mktemp); trap 'rm -f "$$report"' EXIT; \
	  NVIM_HEALTH_REPORT="$$report" nvim --headless "+checkhealth" \
	    "+lua if not vim.wait(120000, function() return vim.bo.filetype == 'checkhealth' end) then vim.cmd('cquit 1') end" \
	    "+lua if vim.fn.writefile(vim.api.nvim_buf_get_lines(0, 0, -1, false), vim.env.NVIM_HEALTH_REPORT) ~= 0 then vim.cmd('cquit 1') end" "+qa!"; \
	  grep -q '[[:alnum:]]' "$$report" || { echo "❌ Empty checkhealth report"; exit 1; }; \
	  awk '/ERROR Graphics protocol: not supported by this terminal\./ { \
	        print "Graphics check skipped (headless). Use :checkhealth vim.health inside the terminal."; next } \
	       /(^|[[:space:]])ERROR([:[:space:]]|$$)/ { print NR, $$0; failed=1; next } \
	       /(^|[[:space:]])WARNING([:[:space:]]|$$)/ { print NR, $$0 } \
	       END { exit failed }' "$$report" || { echo "❌ checkhealth reported errors"; exit 1; }
	@echo "✅ Smoke test complete (WARNINGs are usually optional)."

# Keep the timing loop, report format and comparisons in one place.
bench bench-save bench-compare bench-reset bench-noplugins bench-vs:
	@bash scripts/benchmark.sh "$@" "$(BENCH_DIR)"

bench-clean:
	@echo "🧹 Cleaning Benchmark files..."
	@set -e; dir="$(BENCH_DIR)"; if [ -d "$$dir" ] && [ ! -L "$$dir" ]; then \
	  rm -f -- "$$dir"/bench_*.txt; \
	  rmdir "$$dir" 2>/dev/null || true; \
	fi
	@echo "✅ Done cleaning."

debug:
	nvim --clean init.lua

wezterm:
	brew upgrade --cask wezterm@nightly --greedy-latest   # brew 6 has no --no-quarantine

reset: clean upgrade
