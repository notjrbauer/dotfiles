local wezterm = require('wezterm')
local family = 'JetBrainsMono Nerd Font Mono'

local fonts = {
  font_size = 14,
  font = wezterm.font(family, { weight = 'DemiBold' }),
}

if wezterm.target_triple:find('darwin') then
  local lg_dpi = 80
  fonts.dpi_by_screen = { ['LG ULTRAGEAR+'] = lg_dpi }

  -- The default Light faces lose too much contrast on the 1x LG.
  local dim_rules = {
    { intensity = 'Half', italic = false, font = wezterm.font(family, { weight = 'Regular' }) },
    {
      intensity = 'Half',
      italic = true,
      font = wezterm.font(family, { weight = 'Regular', style = 'Italic' }),
    },
  }

  local function update_rendering(window)
    local overrides = window:get_config_overrides() or {}
    local on_lg = window:get_dimensions().dpi == lg_dpi
    -- Setting overrides triggers another reload. Only update on a display change.
    if on_lg == (overrides.freetype_load_flags == 'FORCE_AUTOHINT') then
      return
    end
    overrides.freetype_load_flags = on_lg and 'FORCE_AUTOHINT' or nil
    overrides.font_rules = on_lg and dim_rules or nil
    window:set_config_overrides(overrides)
  end

  wezterm.on('window-config-reloaded', update_rendering)
  wezterm.on('window-resized', update_rendering)
end

return fonts
