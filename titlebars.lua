-- Omarchy registers its buttons while loading workspace modes. Only intercept
-- that registration, keeping the theme, icons and other button actions intact.
local modes = require("default.hypr.workspace-modes")
local apply = modes.apply
local tileSize, preceding, gaps
modes.apply = function(...)
  local load_plugin = hl.plugin.load
  local bars, add_button
  hl.plugin.load = function(path, ...)
    local result = load_plugin(path, ...)
    if path:match("/omarchy%-hyprland%-titlebars/titlebars%.so$") and hl.plugin.hyprbars then
      bars = hl.plugin.hyprbars
      add_button = bars.add_button
      preceding, gaps, tileSize = 0, 0, nil
      bars.add_button = function(button)
        if button.shape == "tile" then
          tileSize = button.size
          button.action = [[hyprctl dispatch 'hl.dsp.window.float({ action = "toggle", window = "address:%WINDOW%" })']]
        elseif button.shape == "minimize" and o.kuraeowDesktop then
          button.action = o.kuraeowDesktop.minimizeCommand("%WINDOW%")
        elseif not tileSize then
          preceding, gaps = preceding + button.size, gaps + 1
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

-- Hyprbars handles left presses itself. Match its centered button box using
-- the registered sizes and the current logical (not physical pixel) padding.
local target, serial = nil, 0
hl.bind("mouse:273", function()
  if not tileSize then return end
  local w, p = hl.get_active_window(), hl.get_cursor_pos()
  if not w or not p or not w.mapped or w.hidden or w.fullscreen == 2 or o.has_tag(w, "pip") then return end
  local dy = w.at.y - p.y
  if dy <= 0 then return end
  local h = hl.get_config("plugin:hyprbars:bar_height")
  local inset = math.floor((h - tileSize) / 2)
  if dy > h - inset or dy < h - inset - tileSize then return end
  local padding = hl.get_config("plugin:hyprbars:bar_padding")
  local gap = hl.get_config("plugin:hyprbars:bar_button_padding")
  local offset = padding + preceding + gaps * gap
  if w.size.x < offset + tileSize + gap + padding then return end
  local dx = hl.get_config("plugin:hyprbars:bar_buttons_alignment") == "left"
    and p.x - w.at.x or w.at.x + w.size.x - p.x
  if dx < offset or dx > offset + tileSize then return end
  local m = hl.get_monitor_at_cursor()
  if not m or not w.workspace then return end
  local layout = "single"
  if not w.floating then
    for _, other in ipairs(hl.get_workspace_windows(tostring(w.workspace.id))) do
      if other.address ~= w.address and other.mapped and not other.hidden and not other.floating then
        layout = w.workspace.tiled_layout == "dwindle" and "split" or "swap"
        break
      end
    end
  end
  serial = serial + 1
  target = { address = w.address, stable = w.stable_id, workspace = w.workspace.id }
  hl.dispatch(hl.dsp.event(table.concat({ "kuraeow-title", serial,
    math.floor(p.x - m.position.x), math.floor(p.y - m.position.y),
    w.floating and 1 or 0, w.pinned and 1 or 0, w.fullscreen or 0, w.address, layout }, ":")))
end, { non_consuming = true })

local directions = { left = "l", right = "r", up = "u", down = "d" }
function o.kuraeowTitleAction(token, action)
  if not target or token ~= serial then return end
  local t = target
  target = nil
  local w = hl.get_window("address:" .. t.address)
  if not w or not w.mapped or w.hidden or w.stable_id ~= t.stable
      or not w.workspace or w.workspace.id ~= t.workspace then return end
  local win = hl.dsp.window
  local function run(dispatcher) hl.dispatch(dispatcher) end
  if action == "split" or directions[action] or tonumber(action) then
    run(hl.dsp.focus({ window = w }))
    local active = hl.get_active_window()
    if not active or active.address ~= w.address then return end
    if action == "split" then
      run(hl.dsp.layout("togglesplit"))
    elseif directions[action] then
      run(win.swap({ direction = directions[action] }))
    elseif tonumber(action) >= 1 and tonumber(action) <= 10 then
      o.workspaces.move_window(tonumber(action))()
    end
  elseif action == "tile" or action == "float" then
    if w.pinned then run(win.pin({ window = w })) end
    run(win.float({ window = w, action = action == "tile" and "off" or "on" }))
  elseif action == "pin" or action == "unpin" then
    if not w.floating then run(win.float({ window = w, action = "on" })) end
    if w.pinned ~= (action == "pin") then run(win.pin({ window = w })) end
  elseif action == "maximize" or action == "restore" or action == "full" then
    run(win.fullscreen({ window = w, mode = action == "full" and "fullscreen" or "maximized",
      action = action == "restore" and "unset" or "set" }))
  elseif action == "minimize" then
    hl.exec_cmd(o.kuraeowDesktop and o.kuraeowDesktop.minimizeCommand(w.address)
      or "omarchy-hyprland-window-minimize " .. w.address)
  elseif action == "close" then
    run(win.close({ window = w }))
  end
end
