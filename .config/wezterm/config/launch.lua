-- Login zsh via the stable Homebrew symlink (not the version-pinned
-- /usr/local/opt/zsh/bin/zsh-5.9, which breaks on every zsh upgrade).
-- The prefix differs by arch: /opt/homebrew (Apple Silicon) vs /usr/local
-- (Intel). Also check the system path on Linux.
local zsh = '/bin/zsh'
for _, candidate in ipairs({ '/opt/homebrew/bin/zsh', '/usr/local/bin/zsh', '/usr/bin/zsh' }) do
  local f = io.open(candidate, 'r')
  if f then
    f:close()
    zsh = candidate
    break
  end
end

-- A normal app launch reconnects to main. New tabs and panes use the login shell.
local tmux
for _, candidate in ipairs({ '/opt/homebrew/bin/tmux', '/usr/local/bin/tmux', '/usr/bin/tmux' }) do
  local f = io.open(candidate, 'r')
  if f then
    f:close()
    tmux = candidate
    break
  end
end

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
