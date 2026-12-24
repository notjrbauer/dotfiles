# dotfiles

My macOS and Linux setup for zsh, Starship, tmux and Neovim nightly.
Symlinks point back to this checkout. Credentials, Git identities and
agent sessions stay on the machine.

## Get started

With Git, Make and Bash installed, try the installer in a temporary home first.

```sh
git clone https://github.com/notjrbauer/dotfiles.git
cd dotfiles
make test
make help
```

Choose one install command. **Both change your home directory.** The
installer moves existing files and unrelated links at managed paths to
`<path>.bak.<timestamp>`. Check the Git identity below before committing.

| Starting point | Run | What changes |
| --- | --- | --- |
| Tools already installed | `make install` | Link the configs and create missing local settings. |
| Fresh Mac | `make bootstrap` | Install the command line tools, Homebrew packages, Node, Neovim nightly and agent tools. Link the configs and configure the login shell. |
| Fresh Linux machine | `make install` | Install the packages separately with your distribution's tools. Run `make -C .config/nvim install` for nightly. |

Read [bootstrap.sh](bootstrap.sh) and the [Brewfile](Brewfile) before a
full Mac install. In an interactive terminal, bootstrap can add Homebrew zsh
to `/etc/shells` with sudo and switch your login shell with `chsh`. It runs
the Herdr and OMP installers for missing tools and clones the Eng Mode fork
over SSH into `~/eng-mode`.

Some packages and plugins require private access. Check warnings even if
bootstrap finishes. Fix the reported dependency and rerun `make bootstrap`.
Apply Finder, Dock and keyboard defaults separately with `make macos`.
[Hammerspoon](.hammerspoon/init.lua) needs Accessibility permission for
window shortcuts.

Run `exec zsh -l` to start a login shell. The first interactive shell fetches
pinned versions of zsh-autosuggestions and fast-syntax-highlighting.
Check that `command -v nvim` points to `~/.local/bin/nvim` and
`nvim --version` reports a development build.

## What gets linked

```mermaid
flowchart LR
  Install["install.sh"] -->|creates links| Home["Home and XDG paths"]
  Home -->|point to| Repo["Files in this checkout"]
  Install -->|seeds once| Local["Local settings"]
```

Edit a linked file once and every shell or editor that opens it sees the
same source. After a pull, run `make install` to pick up new paths. Run
`make status` to spot broken targets among existing managed links. It
cannot find a link you deleted. The [installer tests](tests/install.sh)
check backups and repeat installs. The [pre-commit hook](.githooks/pre-commit)
checks staged changes for credentials when no other hook path is configured.

Keep local overrides in the files below. The installer preserves existing
local settings. OMP's `config.yml` is linked, so check `git diff` after using
`/settings`.

| Setting | Where it lives |
| --- | --- |
| Git identity | Set `~/.gitconfig.work` for repos under `~/dev/` and `~/.gitconfig.personal` for `~/dev/notjrbauer/`. Check `git config --show-origin user.email` inside the repo. |
| Other Git overrides | `~/.gitconfig.local` |
| Shell secrets and machine variables | `~/.zshenv.local`. Keep secrets out of the linked zsh directory. |
| tmux overrides | `~/.tmux.conf.local`. For Wayland, set `set -s copy-command "wl-copy"`. |
| Claude and Codex preferences | `~/.claude/settings.json` and `~/.codex/config.toml` |

Before moving the checkout, run `make uninstall`. Run `make install` in its
new location. To rebuild the links in place, use `make relink`. Uninstall
removes managed links to this checkout. It leaves backups, local settings,
manual links and separate checkouts alone. Check the hook paths in
`~/.claude/settings.json` before using Claude Code after uninstalling.

## Terminal shortcuts

[WezTerm](.config/wezterm/) opens or reattaches to the `main` tmux session
when available. Detaching leaves a login shell. New tabs and splits start
a login shell, as does [Ghostty](.config/ghostty/config).

| Task | Keys or command |
| --- | --- |
| Create a tmux window or split | `Ctrl+a`, then `c` for a window, `s` for top and bottom or `v` for side by side |
| Move or zoom | `Ctrl+h/j/k/l` navigates panes. Inside Vim or fzf, use `Ctrl+a` then `h/j/k/l` to target tmux. Use `Ctrl+a` then `z` to zoom. |
| Copy text | Drag to select, then `y` to copy or `D` to copy to the end of the line. Hold Shift while dragging for the terminal's own selection. |
| Preview a file | Copy its absolute path in tmux, then `Ctrl+a` and `Shift+p`. Press `q` to close. In the Codex file sidebar, `Ctrl+x` then `z` enlarges a preview. |
| Save or restore a layout | `Ctrl+a` then `Shift+w` saves. `Ctrl+a` then `Shift+v` restores missing sessions. Check any proposed resume command before pressing Enter. |
| Start Docker | `colima start`, then `docker --context colima info` |

Use `ts` or `Ctrl+s` in zsh to pick a tmux session. The [tmux guide](docs/tmux.md)
covers agent badges and [snapshot recovery](.config/tmux/tmux-snapshot). The Brewfile uses a development build. Debian 12's tmux 3.3a
rejects some bindings and terminal options. Run `make test-tmux` on private
test servers before reloading a live session with `Ctrl+a` then `r`.

Both terminals use JetBrainsMono Nerd Font Mono at 14 pt. On macOS,
[WezTerm's font settings](.config/wezterm/config/fonts.lua) set the LG
ULTRAGEAR+ to 80 DPI. Raise `lg_dpi` and press `Cmd+R` for a larger size.
Use `Cmd+=` to zoom temporarily and `Cmd+0` to reset.

The [zsh startup files](.config/zsh/) load the environment, set the login
PATH and start [Starship](.config/starship.toml). The prompt shows `[ro]`
in a read-only directory. Press `Esc` for Normal mode and `i` to type.
Zsh, Neovim and the seeded Claude config also accept `jj` to leave Insert mode.

## Neovim nightly

[init.lua](.config/nvim/init.lua) uses `vim.pack`, native LSP and
treesitter. Press `Space w` to save, `Space f s` to search workspace
symbols or `Space a d` to [review the working tree in Atlas](.claude/agents/README.md#reviewing-a-diff).

| Task | Run from the repo root |
| --- | --- |
| Check formatting, startup, keymaps and health | `make -C .config/nvim fmt-check test` |
| Upgrade nightly | `make -C .config/nvim upgrade` |
| Install stable alongside nightly as `nvim-stable` | `make -C .config/nvim stable` |
| Update plugins | `make -C .config/nvim plugins-update`, then review the `nvim-pack-lock.json` diff |
| Restore plugins | Restore the desired lockfile, then run `make -C .config/nvim plugins-restore` |
| Install language servers on macOS | `make -C .config/nvim servers` |

**A custom upgrade replaces the entire `NVIM_PREFIX` directory.** Choose a
dedicated directory and set `NVIM_BIN_LINK` outside it. For an older custom
install without a marker, verify that the prefix contains only that release
before running the printed `touch` command. Never mark a shared directory.

Use `:checkhealth vim.lsp` to inspect clients. Python uses Pyright and Ruff.
JavaScript and TypeScript require TypeScript 7 or newer for `tsc`. Go
templates use gopls. Marksman indexes [Markdown and MDX](.config/marksman/config.toml).
Deleting the last buffer with `:bdelete` starts a 30-second grace period
before the client stops.

## Agents and skills

Run `claude auth login` once per machine. The [Claude setup guide](.claude/README.md)
covers the [settings template](.claude/settings.template.json), rules and hooks.
Each agent, skill, rule and hook gets its own link so local additions stay
outside this repo. Compare the template with existing settings to adopt
new defaults. Use `/config` in Claude or `/vim` in Codex to change editing mode.
To enable Vim mode for new Codex sessions, set `vim_mode_default = true`
under `[tui]` in `~/.codex/config.toml`.

| Task | Where to start |
| --- | --- |
| Find a reviewer or skill | [Claude roster](.claude/agents/README.md), [OMP reviewers](.omp/agent/agents/README.md), [Codex project skills](.agents/skills/) |
| Refresh shared workflow skills and OMP reviewers | `./install.sh --ai-workflow` |
| Refresh [selected private skills](.claude/agents/README.md#sharing-private-skills) | `./install.sh --private-skills` |
| Link the optional EchoSpool checkout | `./install.sh --echospool`, then follow the [review and recovery guide](docs/echospool.md) |
| Add standalone instructions and hooks to another repository | [Read the scaffold guide](agents-scaffold/README.md), then run `./agents-scaffold/install.sh ~/code/some-project` |

For this repo's commit rules, see [CLAUDE.md](.claude/CLAUDE.md). Leave AI
attribution out of commits.
