-- Login zsh via the stable Homebrew symlink (not the version-pinned
-- /usr/local/opt/zsh/bin/zsh-5.9, which breaks on every zsh upgrade).
-- The prefix differs by arch: /opt/homebrew (Apple Silicon) vs /usr/local
-- (Intel). Also check the system path on Linux.
local function find_program(name)
  for _, dir in ipairs({ '/opt/homebrew/bin/', '/usr/local/bin/', '/usr/bin/' }) do
    local candidate = dir .. name
    local f = io.open(candidate, 'r')
    if f then
      f:close()
      return candidate
    end
  end
end

-- A normal app launch reconnects to main. New tabs and panes use the login shell.
local zsh = find_program('zsh') or '/bin/zsh'
local tmux = find_program('tmux')
local config = { default_prog = { zsh, '-l' } }
if tmux then
  -- Detaching from the startup session leaves a shell in that tab.
  config.default_gui_startup_args = {
    'start',
    '--',
    zsh,
    '-l',
    '-c',
    string.format('%q new-session -A -s main; exec %q -l', tmux, zsh),
  }
end

return config
