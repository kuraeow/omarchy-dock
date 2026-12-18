-- Omarchy registers its buttons while loading workspace modes. Only intercept
-- that registration, keeping the theme, icons and other button actions intact.
local modes = require("default.hypr.workspace-modes")
local apply = modes.apply
modes.apply = function(...)
  local load_plugin = hl.plugin.load
  local bars, add_button
  hl.plugin.load = function(path, ...)
    local result = load_plugin(path, ...)
    if path:match("/omarchy%-hyprland%-titlebars/titlebars%.so$") and hl.plugin.hyprbars then
      bars = hl.plugin.hyprbars
      add_button = bars.add_button
      bars.add_button = function(button)
        if button.shape == "tile" then
          button.action = [[hyprctl dispatch 'hl.dsp.window.float({ action = "toggle", window = "address:%WINDOW%" })']]
        end
        return add_button(button)
      end
    end
    return result
  end
  local ok, err = pcall(apply, ...)
  hl.plugin.load = load_plugin
  if bars then bars.add_button = add_button end
  if not ok then error(err) end
  if not bars then return end

  -- An empty workspace tag also allows tiled windows. Keep PiP and HUDs bare.
  hl.config({ plugin = { hyprbars = { workspace_tag = "" } } })
  hl.window_rule({ match = { class = o.chromium_browsers }, ["hyprbars:no_bar"] = false })
  hl.window_rule({ match = { tag = "pip" }, ["hyprbars:no_bar"] = true })
end
