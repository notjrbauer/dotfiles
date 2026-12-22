.PHONY: clean install nightly stable upgrade plugins plugins-update plugins-restore plugins-reinstall servers fmt fmt-check reset test help bench bench-save bench-compare bench-reset bench-noplugins bench-vs bench-clean wezterm debug

# Benchmark directory
BENCH_DIR := ./.benchmarks
TIMESTAMP := $(shell date +%Y%m%d_%H%M%S)

# Neovim nightly installer (no Homebrew): downloads the release tarball,
# extracts it under ~/.local/nvim-<channel>, and symlinks ~/.local/bin/nvim
# (which .zprofile puts ahead of the brew prefix on PATH).
NVIM_INSTALL := ./scripts/install-nvim-nightly.sh

# Display available commands
help:
	@echo "Available commands:"
	@echo "  make clean           - 🧹 Clear generated Lua and Catppuccin caches"
	@echo "  make install         - ⬇️  Install Neovim Nightly (download + symlink)"
	@echo "  make stable          - ⬇️  Install the latest Neovim stable release"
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
	@echo "  make bench-reset     - 🔄 Benchmark before/after reset"
	@echo "  make bench-noplugins - 🚀 Benchmark without plugins (--clean)"
	@echo "  make bench-vs        - ⚔️  Compare with/without plugins"
	@echo "  make bench-clean     - ♻️  Clean bench directory"
	@echo "  make wezterm         - ♻️  Clean and upgrade wezterm"
	@echo "  make debug           - 🆘  Start without deps"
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
TS_WAIT = if _G.ts_pending then _G.ts_pending:wait(300000) end

plugins:
	@echo "📦 Installing Plugins..."
	# Config uses vim.pack: a headless startup runs vim.pack.add and installs
	# any missing plugins, then quits. (Old lazy.nvim "+Lazy! sync" is gone.)
	nvim --headless "+lua $(TS_WAIT) print('plugins ready')" +qa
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
	nvim --headless "+lua vim.pack.update(nil, { force = true }); $(TS_WAIT)" +qa
	@echo "✅ Plugins updated. Review: git diff -- .config/nvim/nvim-pack-lock.json"

# Back out a bad update: re-checkout every plugin at the revision recorded in the
# lockfile. target='lockfile' ignores each spec's `version`, so this is a revert,
# not an update — pair it with `git checkout` on the lockfile to go further back.
plugins-restore:
	@echo "⏪ Restoring plugins to lockfile revisions…"
	nvim --headless "+lua vim.pack.update(nil, { force = true, target = 'lockfile' }); $(TS_WAIT)" +qa
	@echo "✅ Plugins restored to nvim-pack-lock.json."

# Force a clean re-fetch of every vim.pack plugin. Removes ONLY the pack tree
# (~/.local/share/nvim/site/pack/core) so shada and state survive; the next
# headless start re-runs vim.pack.add and clones each spec fresh. Use when a
# plugin checkout is corrupt or you want a known-good tree.
plugins-reinstall:
	@echo "📦 Reinstalling plugins (vim.pack tree only)…"
	rm -rf ~/.local/share/nvim/site/pack/core
	nvim --headless "+lua $(TS_WAIT) print('plugins reinstalled')" +qa
	@echo "✅ Plugins reinstalled (state and cache untouched)."

# Install the LSP servers this config expects onto your PATH — the replacement
# for mason's ensure_installed now that mason is gone. nvim-lspconfig resolves
# each server from PATH and native vim.lsp.enable() enables them. Re-run to
# upgrade where the underlying tool supports it.
#   clangd ships with the Xcode Command Line Tools. init.lua also detects Homebrew LLVM.
#   zls must match your Zig version; brew's zls tracks recent Zig releases.
servers:
	@echo "🔧 Installing LSP servers…"
	brew install lua-language-server marksman typescript zls
	go install golang.org/x/tools/gopls@latest
	rustup component add rust-analyzer
	uv tool install --upgrade ruff
	npm install -g pyright
	@echo "✅ Servers installed. Keep the Go, Cargo, uv and npm bin directories on PATH."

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
	@# nvim exits 0 after a Lua error in init.lua, so the exit code is no gate:
	@# anything on stderr is.
	@err=$$(nvim --headless "+lua $(TS_WAIT)" +qa 2>&1 >/dev/null); \
	  if [ -n "$$err" ]; then printf '%s\n' "$$err"; echo "❌ init.lua load wrote to stderr"; exit 1; fi; \
	  echo "init.lua loaded: ok"
	@echo "→ running :checkhealth …"
	@# Nightly sets the checkhealth filetype once the asynchronous checks finish.
	@set -e; report=$$(mktemp); trap 'rm -f "$$report"' EXIT; \
	  NVIM_HEALTH_REPORT="$$report" nvim --headless "+checkhealth" \
	    "+lua if not vim.wait(120000, function() return vim.bo.filetype == 'checkhealth' end) then vim.cmd('cquit 1') end" \
	    "+lua if vim.fn.writefile(vim.api.nvim_buf_get_lines(0, 0, -1, false), vim.env.NVIM_HEALTH_REPORT) ~= 0 then vim.cmd('cquit 1') end" "+qa!"; \
	  grep -q '[[:alnum:]]' "$$report" || { echo "❌ Empty checkhealth report"; exit 1; }; \
	  awk '/ERROR Graphics protocol: not supported by this terminal\./ { \
	        print "Graphics check skipped (headless). Use :checkhealth vim.health inside the terminal."; next } \
	       /(^|[[:space:]])(ERROR|WARNING)([[:space:]]|$$)/ { print NR, $$0 } \
	       /ERROR/ { failed=1 } \
	       END { exit failed }' "$$report" || { echo "❌ checkhealth reported errors"; exit 1; }
	@echo "✅ Smoke test complete (WARNINGs are usually optional)."

# Create benchmark directory if it doesn't exist
$(BENCH_DIR):
	@mkdir -p $(BENCH_DIR)

# Run a quick startup benchmark
bench:
	@echo "⏱️  Running Neovim startup benchmark..."
	@echo "Running 10 iterations..."
	@for i in 1 2 3 4 5 6 7 8 9 10; do \
		/usr/bin/time -p nvim --headless +qa 2>&1 | grep real | awk '{print $$2}'; \
	done > /tmp/nvim_bench.tmp
	@echo "📊 Results:"
	@awk '{s+=$$1} END {printf "Average: %.3fs\n", s/NR}' /tmp/nvim_bench.tmp
	@sort -n /tmp/nvim_bench.tmp | head -1 | awk '{printf "Min:     %.3fs\n", $$1}'
	@sort -n /tmp/nvim_bench.tmp | tail -1 | awk '{printf "Max:     %.3fs\n", $$1}'
	@rm /tmp/nvim_bench.tmp

# Save detailed benchmark with timestamp
bench-save: $(BENCH_DIR)
	@echo "💾 Saving detailed benchmark..."
	@echo "# Neovim Startup Benchmark - $(TIMESTAMP)" > $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@echo "# Neovim version:" >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@nvim --version | head -1 >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@echo "" >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@echo "## Timing Summary (10 runs):" >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@for i in 1 2 3 4 5 6 7 8 9 10; do \
		/usr/bin/time -p nvim --headless +qa 2>&1 | grep real | awk '{print $$2}'; \
	done > /tmp/nvim_bench.tmp
	@# Calculate stats using shell commands
	@awk '{s+=$$1} END {printf "Average: %.3fs\n", s/NR}' /tmp/nvim_bench.tmp >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@sort -n /tmp/nvim_bench.tmp | head -1 | awk '{printf "Min:     %.3fs\n", $$1}' >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@sort -n /tmp/nvim_bench.tmp | tail -1 | awk '{printf "Max:     %.3fs\n", $$1}' >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@sort -n /tmp/nvim_bench.tmp | awk 'NR==5{printf "Median:  %.3fs\n", $$1}' >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@echo "" >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@echo "## Detailed Startup Analysis:" >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@nvim --startuptime /tmp/nvim_startup.log --headless +qa
	@head -20 /tmp/nvim_startup.log >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@echo "..." >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@tail -10 /tmp/nvim_startup.log >> $(BENCH_DIR)/bench_$(TIMESTAMP).txt
	@rm /tmp/nvim_bench.tmp /tmp/nvim_startup.log
	@echo "✅ Benchmark saved to $(BENCH_DIR)/bench_$(TIMESTAMP).txt"

# Compare two benchmark files
bench-compare: $(BENCH_DIR)
	@echo "📊 Available benchmark files:"
	@ls -1 $(BENCH_DIR)/bench_*.txt 2>/dev/null | nl || (echo "No benchmark files found. Run 'make bench-save' first." && exit 1)
	@echo ""
	@read -p "Enter number for first benchmark: " first; \
	read -p "Enter number for second benchmark: " second; \
	file1=$$(ls -1 $(BENCH_DIR)/bench_*.txt | sed -n "$${first}p"); \
	file2=$$(ls -1 $(BENCH_DIR)/bench_*.txt | sed -n "$${second}p"); \
	if [ -f "$$file1" ] && [ -f "$$file2" ]; then \
		echo "🔍 Comparing $$file1 vs $$file2"; \
		echo ""; \
		echo "=== First Benchmark ==="; \
		grep -A 4 "Timing Summary" "$$file1"; \
		echo ""; \
		echo "=== Second Benchmark ==="; \
		grep -A 4 "Timing Summary" "$$file2"; \
		echo ""; \
		echo "📈 Comparison:"; \
		avg1=$$(grep "Average:" "$$file1" | awk '{print $$2}' | sed 's/s//'); \
		avg2=$$(grep "Average:" "$$file2" | awk '{print $$2}' | sed 's/s//'); \
		awk -v a1="$$avg1" -v a2="$$avg2" 'BEGIN { \
			diff = a2 - a1; \
			percent = (diff / a1) * 100; \
			if (diff > 0) { \
				printf "⚠️  Slower by %.3fs (%.1f%% increase)\n", diff, percent; \
			} else if (diff < 0) { \
				printf "🚀 Faster by %.3fs (%.1f%% improvement)\n", -diff, -percent; \
			} else { \
				printf "🟰 No significant change\n"; \
			} \
		}'; \
	else \
		echo "❌ Invalid selection. File1: [$$file1] File2: [$$file2]"; \
	fi

# Benchmark before and after reset
bench-reset: $(BENCH_DIR)
	@echo "🔄 Running benchmark before/after reset..."
	@echo "📊 Benchmarking current state..."
	@$(MAKE) bench-save
	@echo ""
	@echo "♻️  Performing reset..."
	@$(MAKE) reset
	@$(MAKE) plugins
	@echo ""
	@echo "📊 Benchmarking after reset..."
	@$(MAKE) bench-save
	@echo ""
	@echo "🔍 Comparing results..."
	@files=$$(ls -1t $(BENCH_DIR)/bench_*.txt | head -n 2); \
	file1=$$(echo "$$files" | sed -n '1p'); \
	file2=$$(echo "$$files" | sed -n '2p'); \
	if [ -f "$$file1" ] && [ -f "$$file2" ]; then \
		echo "Before reset: $$(grep "Average:" "$$file2" | awk '{print $$2}')"; \
		echo "After reset:  $$(grep "Average:" "$$file1" | awk '{print $$2}')"; \
		echo ""; \
		before=$$(grep "Average:" "$$file2" | awk '{print $$2}' | sed 's/s//'); \
		after=$$(grep "Average:" "$$file1" | awk '{print $$2}' | sed 's/s//'); \
		awk -v b="$$before" -v a="$$after" 'BEGIN { \
			diff = a - b; \
			percent = (diff / b) * 100; \
			if (diff > 0) { \
				printf "⚠️  Slower by %.3fs (%.1f%% increase)\n", diff, percent; \
			} else if (diff < 0) { \
				printf "🚀 Faster by %.3fs (%.1f%% improvement)\n", -diff, -percent; \
			} else { \
				printf "🟰 No significant change\n"; \
			} \
		}'; \
	else \
		echo "❌ Could not find benchmark files for comparison"; \
	fi
# Benchmark without plugins
bench-noplugins:
	@echo "🚀 Running Neovim startup benchmark (no plugins)..."
	@echo "Running 10 iterations with --clean..."
	@for i in 1 2 3 4 5 6 7 8 9 10; do \
		/usr/bin/time -p nvim --clean --headless +qa 2>&1 | grep real | awk '{print $$2}'; \
	done > /tmp/nvim_bench_clean.tmp
	@echo "📊 Results (No Plugins):"
	@awk '{s+=$$1} END {printf "Average: %.3fs\n", s/NR}' /tmp/nvim_bench_clean.tmp
	@sort -n /tmp/nvim_bench_clean.tmp | head -1 | awk '{printf "Min:     %.3fs\n", $$1}'
	@sort -n /tmp/nvim_bench_clean.tmp | tail -1 | awk '{printf "Max:     %.3fs\n", $$1}'
	@rm /tmp/nvim_bench_clean.tmp

# Compare with and without plugins
bench-vs:
	@echo "⚔️  Benchmarking Neovim: With vs Without Plugins"
	@echo ""
	@echo "🔧 Benchmarking WITH plugins..."
	@for i in 1 2 3 4 5 6 7 8 9 10; do \
		/usr/bin/time -p nvim --headless +qa 2>&1 | grep real | awk '{print $$2}'; \
	done > /tmp/nvim_bench_with.tmp
	@echo ""
	@echo "🚀 Benchmarking WITHOUT plugins (--clean)..."
	@for i in 1 2 3 4 5 6 7 8 9 10; do \
		/usr/bin/time -p nvim --clean --headless +qa 2>&1 | grep real | awk '{print $$2}'; \
	done > /tmp/nvim_bench_without.tmp
	@echo ""
	@echo "📊 COMPARISON RESULTS:"
	@echo "===================="
	@echo "With plugins:    $$(awk '{s+=$$1} END {printf "%.3fs", s/NR}' /tmp/nvim_bench_with.tmp)"
	@echo "Without plugins: $$(awk '{s+=$$1} END {printf "%.3fs", s/NR}' /tmp/nvim_bench_without.tmp)"
	@echo ""
	@awk 'FNR==NR{with+=$$1; with_count++; next} {without+=$$1; without_count++} END { \
		with_avg = with/with_count; \
		without_avg = without/without_count; \
		diff = with_avg - without_avg; \
		if (diff > 0) { \
			slowdown = (diff / without_avg) * 100; \
			printf "🐌 Plugins add %.3fs overhead (%.1f%% slower)\n", diff, slowdown; \
		} else { \
			printf "🤔 Unexpected result: plugins faster?\n"; \
		} \
	}' /tmp/nvim_bench_with.tmp /tmp/nvim_bench_without.tmp
	@rm /tmp/nvim_bench_with.tmp /tmp/nvim_bench_without.tmp

bench-clean:
	@echo "🧹 Cleaning Benchmark files..."
	@rm -rf $(BENCH_DIR)
	@echo "✅ Done cleaning."

debug:
	nvim --clean init.lua

wezterm:
	brew upgrade --cask wezterm@nightly --greedy-latest   # brew 6 has no --no-quarantine

reset: clean upgrade
