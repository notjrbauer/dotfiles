local wezterm = require('wezterm')
local backdrops = require('utils.backdrops')
local scheme = 'Catppuccin Mocha'
local fonts = require('config.fonts')

return {
  -- Rendering. WebGpu is a real choice (the default reverted to OpenGL in
  -- 20240128). No adapter pinning: the old pick_best() forced the discrete
  -- Radeon on for a terminal, and webgpu_preferred_adapter overrides
  -- webgpu_power_preference anyway, so one of the two was always dead.
  -- Keep the default frame limit. animation_fps controls cursor and bell easing.
  front_end = 'WebGpu',
  animation_fps = 60,

  -- Cursor
  default_cursor_style = 'BlinkingBlock',
  cursor_blink_rate = 650,
  cursor_blink_ease_in = 'EaseOut',
  cursor_blink_ease_out = 'EaseOut',

  -- Styling
  underline_thickness = '1.5pt',
  color_scheme = scheme,
  font = fonts.font,
  font_size = fonts.font_size,
  dpi_by_screen = fonts.dpi_by_screen,

  -- Background
  background = backdrops:initial_options(wezterm.color.get_builtin_schemes()[scheme].background),

  -- Window
  window_padding = {
    left = '1cell',
    right = '1cell',
    top = 10,
    bottom = 7.5,
  },
  initial_rows = 35,
  initial_cols = 100,
  window_decorations = 'RESIZE',
  window_close_confirmation = 'NeverPrompt',
  adjust_window_size_when_changing_font_size = false,

  enable_tab_bar = false,
  switch_to_last_active_tab_when_closing_tab = true,

  -- Inactive pane styling
  inactive_pane_hsb = {
    saturation = 0.9,
    brightness = 0.65,
  },

  -- Bell: visual only. Claude Code's preferredNotifChannel is terminal_bell,
  -- and the default audible_bell (SystemBeep) rang the macOS alert on top of
  -- the alert clip tmux-agent-state plays. The tmux badge and the clip carry
  -- the signal; the fade below is the visible one.
  audible_bell = 'Disabled',
  visual_bell = {
    fade_in_function = 'EaseIn',
    fade_in_duration_ms = 250,
    fade_out_function = 'EaseOut',
    fade_out_duration_ms = 250,
    target = 'CursorColor',
  },
}
