# dotfiles

Personal macOS/Linux dev environment. The installer symlinks shared
dotfiles into `$HOME` and `$XDG_CONFIG_HOME` and seeds machine-local settings
on first install.

## Install

### Fresh machine

```sh
git clone https://github.com/notjrbauer/dotfiles.git && cd dotfiles
make bootstrap    # CLT + Homebrew + brew bundle + symlinks + node LTS + nvim nightly
exec zsh -l
```

On macOS, check the bootstrap output for packages that failed to install.
Fix the reported problem and rerun `make bootstrap`. On Linux, bootstrap
only links the dotfiles. Install packages with your distribution's tools.
The tmux config targets the development build used in the Brewfile.
Debian 12's tmux 3.3a rejects several bindings and terminal options.
Use `make test-tmux` to check your build before reloading a live session.

### After pulling changes

Linked files already point at this checkout. Run the installer to pick up
new entries or replace missing links.

```sh
make install
make status       # check existing links for missing targets
```

`make install` backs up real files and foreign symlinks at managed paths as
`<path>.bak.<timestamp>` before linking. Run `make uninstall` before moving
the checkout, then `make install` in its new location. Otherwise the old
links get the same backup treatment.

Set your Git identity in `~/.gitconfig.work` and `~/.gitconfig.personal`.
Keep other Git overrides in `~/.gitconfig.local` and shell secrets in
`~/.zshenv.local`. The installer creates these files if they're missing.

```sh
make uninstall   # remove managed links to this checkout
make relink      # uninstall, then install again
make test        # check the installers offline in a temporary home
make test-tmux   # test snapshots on private tmux servers
make help        # list targets
```

`status` and `uninstall` match both the installed path and its target.
They leave manual links at other paths, backups, machine-local files and
links to separate checkouts such as EchoSpool alone. After uninstalling,
check the hook paths in `~/.claude/settings.json` before using Claude Code.

## Layout

| Path | What |
|------|------|
| `.zshenv` | Sets `ZDOTDIR` to `$XDG_CONFIG_HOME/zsh` (default `~/.config/zsh`) and loads the environment |
| `.config/zsh/` | `ZDOTDIR`: `.zshenv` (env), `.zprofile` (PATH), `.zshrc` (interactive + aliases) |
| `.config/starship.toml` | Prompt config |
| `.config/nvim/` | Neovim nightly with Catppuccin Mocha, native LSP, `vim.pack`, blink.cmp, fzf-lua and treesitter |
| `.config/wezterm/` | WezTerm with built-in Catppuccin Mocha and JetBrainsMono Nerd Font Mono |
| `.config/ghostty/` | Ghostty with [Catppuccin’s Mocha theme](https://github.com/catppuccin/ghostty), a login shell and native tabs and splits |
| `.config/herdr/config.toml` | herdr (agent multiplexer) — prefix `C-a` like tmux, system toasts, one alert clip |
| `.omp/agent/` | omp — model roles, approval mode, MCP, rules; runtime state stays in `~/.omp` |
| `.gitconfig`, `.psqlrc`, `.tmux.conf`, `Brewfile` | Git / psql / tmux / Homebrew bundle |
| `docs/` | [tmux sessions, panes and copy/paste](docs/tmux.md) · [EchoSpool peer discovery and Herdr setup](docs/echospool.md) |
| `.claude/` | **Portable Claude Code config** — global rules, curated agents, settings |
| `agents-scaffold/` | Drop-in **agentic project scaffold** for *other* repos |

## Agents and skills

`install.sh` links each agent, skill, rule and hook separately in `~/.claude/`.
Files you add alongside them stay local. See the [Claude setup guide](.claude/README.md).

- **[`.claude/CLAUDE.md`](.claude/CLAUDE.md)** — global defaults loaded into
  every session (ethos, commit rules, stop-and-ask thresholds).
- Three [subagents](.claude/agents/README.md) investigate unfamiliar code,
  review changes for security issues, and review language idioms. Claude
  loads [language and tool rules](.claude/rules/) when files match their paths.
- **[Claude settings template](.claude/settings.template.json)** — portable
  permission rules, hooks and terminal preferences for a fresh install.

With Claude Code installed, run `claude auth login`. Configure
models, plugins and integrations on that machine. Claude saves user settings
in `~/.claude/settings.json`. Subsequent installs preserve that file.

OMP reads `~/.claude/skills` and has its own
[reviewer definitions](.omp/agent/agents/README.md). Codex reads selected
shared skills in `~/.agents/skills` and [project skills](.agents/skills/)
when you work in this checkout.

| When you change | Run |
|---|---|
| A plugin that supplies shared skills or an OMP reviewer | `./install.sh --ai-workflow` |
| [Private skill selections](.claude/agents/README.md#sharing-private-skills) in `~/.local/share/private-skills` | `./install.sh --private-skills` |
| The optional [EchoSpool checkout](docs/echospool.md) | `./install.sh --echospool` |

## Terminal and display

Launching WezTerm without a subcommand creates or reattaches to the `main`
tmux session when tmux is available. Detaching leaves a login shell.
New WezTerm tabs, windows and splits start a login shell. Use `C-a c` for a
new window inside tmux.

WezTerm and Ghostty use `JetBrainsMono Nerd Font Mono` at 14 pt with
coding ligatures and single-cell icons. WezTerm calls weight 600
[DemiBold](.config/wezterm/config/fonts.lua) and Ghostty calls it
[SemiBold](.config/ghostty/config). Both use ExtraBold for bold text.
Terminal Neovim inherits the font and smoothing from its terminal.

On macOS, [WezTerm](.config/wezterm/config/fonts.lua) sets `LG ULTRAGEAR+`
to 80 DPI. At that DPI it uses FreeType auto-hinting and Regular for dim
text. The laptop keeps its default rendering. Try `Cmd+=` for larger text
and `Cmd+0` to reset. To keep a larger size on the LG, raise `lg_dpi` and
press `Cmd+R` to reload.

Both terminals support Kitty graphics. For a larger preview in Codex, focus
the file sidebar and press `Ctrl+X`, then `z`. If an image fails or a document
shows source, press `c` in the sidebar, then `Ctrl+A`, `Shift+P` for the
[tmux preview](docs/tmux.md#file-previews). Close it with `q`.

### Vim editing in prompts

Use `Esc` for Normal mode and `i` to type. Try `0` to jump to the start of
the line, `w` to move a word and `dw` to delete a word. Zsh, Neovim and
Claude Code also accept `jj` to leave Insert mode.

| App | Change modes | Default for new sessions |
| --- | --- | --- |
| Codex CLI | `/vim` toggles Vim editing for the session | Set `vim_mode_default = true` under `[tui]` in `~/.codex/config.toml` |
| Claude Code | `/config` → Editor mode | Set `"editorMode": "vim"` and `"vimInsertModeRemaps": { "jj": "<Esc>" }` in `~/.claude/settings.json` |

The installer seeds missing settings files and preserves existing ones.

## Neovim

This config targets **Neovim nightly**. macOS bootstrap and
`make -C .config/nvim install` put it at `~/.local/bin/nvim`. On Linux,
run that install target after bootstrap. A new login shell puts this
directory ahead of Homebrew. Check with `command -v nvim` and `nvim --version`.
The optional `make -C .config/nvim stable` installs `nvim-stable` separately.

Press `Space w` to save, `Space f s` to search workspace symbols, or
`Space a` for [Atlas reviews](.claude/agents/README.md#reviewing-a-diff).
To update the nightly build and plugins, run these commands from the repo root.

```sh
make -C .config/nvim upgrade
make -C .config/nvim plugins-update
make -C .config/nvim fmt-check test
```

The installer checks the new Neovim binary before replacing the old one.
For a custom install, set `NVIM_PREFIX` to a new, dedicated directory and
`NVIM_BIN_LINK` to a separate path for the symlink. The installer leaves
unrelated files and links in place.

If you used a custom `NVIM_PREFIX` before the installer added its marker,
confirm the directory contains only that Neovim release. Run the `touch`
command the installer prints once, then retry the upgrade.
The installer replaces the entire directory. Never mark a shared prefix.

Review the generated `nvim-pack-lock.json` diff after a plugin update.
To restore a previous set, put the desired lockfile back and run
`make -C .config/nvim plugins-restore`.

### Language servers

Run `make -C .config/nvim servers` to install the language servers on macOS.
Neovim starts clients when a buffer matches the filetype and workspace.
Python uses Pyright for types and Ruff for linting. JavaScript and TypeScript
use the standard `tsc` configuration from nvim-lspconfig, which requires
TypeScript 7 or newer.
Go templates (`.gotmpl`) use gopls. Marksman indexes Markdown and MDX
headings using the [shared extension list](.config/marksman/config.toml).

Run `:checkhealth vim.lsp` to see active clients. Switching windows keeps
buffers loaded. After you delete a server’s last buffer with `:bdelete`,
Neovim gives it 30 seconds to be reused before stopping it.

## agents-scaffold

A portable, self-contained working system for agentic development — an
`AGENTS.md`, an ADR log, a session journal, a human-decision queue, and
enforcing git hooks — to drop into any *other* repo:

```sh
./agents-scaffold/install.sh ~/code/some-project
```

It deliberately does **not** depend on this repo's `~/.claude` globals, so it
stands alone on teammates' machines and CI. See
[`agents-scaffold/README.md`](agents-scaffold/README.md).

## Stack

- **Shell:** zsh, two plugins (syntax highlighting, autosuggestions) sourced without a manager, XDG layout via `ZDOTDIR`
- **Prompt:** [starship](https://starship.rs)
- **Terminal:** [WezTerm](https://wezterm.org) (a [Ghostty](https://ghostty.org) config is maintained in parallel)
- **Editor:** [Neovim](https://neovim.io) nightly
- **Tools:** fnm (node) · colima (docker) · zoxide (`j`) · fzf · eza · bat

## Conventions

- **tmux** uses the Homebrew HEAD build and Mocha colors. Use one session
  per project and one window per task. Press `C-a`, then `s` or `v` to split,
  `h/j/k/l` to move, `z` to zoom or `[` for copy mode. The
  [tmux guide](docs/tmux.md) covers session shortcuts and shell helpers.
- In tmux copy mode, dragging highlights text. Press `y` to copy the selection
  or `D` to copy to the end of the line.
- **Pane movement is Vim- and fzf-aware:** bare `C-h/j/k/l` moves between
  tmux panes, and inside Neovim or fzf is passed through (Neovim hops to the
  next tmux pane at a window edge). `C-a h/j/k/l` is the explicit-prefix form.
  `Cmd+C`/`Cmd+V` are the terminal's own copy/paste (in a full-screen TUI, hold
  **Shift while dragging** to select first) — inside tmux, prefer `y`.
- **Docker** uses the Homebrew CLI. Start Colima with `colima start` and check the daemon with `docker --context colima info`.
- **AI commits:** no AI attribution — never add `Assisted-by:` or
  `Co-Authored-By:` for an AI; the owner attributes manually. See
  `.claude/CLAUDE.md`.
