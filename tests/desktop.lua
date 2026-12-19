-- Run with lua tests/desktop.lua from the repository root.
local windows, event, pending, held
o = { rebind = function() end, has_tag = function(w, tag) return w.origin == tag end }
hl = {
  timer = function(callback) pending = callback end,
  is_key_down = function() return held end,
  bind = function() end, on = function() end,
  get_active_workspace = function() return { id = 1 } end,
  get_windows = function() return windows end,
  dsp = { event = function(data) return data end },
  dispatch = function(data) if data then event = data end end,
}
dofile("desktop.lua")
local switch = o.kuraeowDesktop
local function window(name, rank, floating)
  return { address = name, focus_history_id = rank, active = rank == 0,
    mapped = true, floating = floating, workspace = { id = 1, name = "1" } }
end
local function step(delta, expected)
  switch.step(delta)
  assert(event:gsub(":%d+$", "") == "kuraeow-switch:" .. expected, event)
end

-- A more recently used floating or minimized app must not split the tile cycle.
for _, minimized in ipairs({false, true}) do
  local app = window("app", 1, true)
  if minimized then
    app.workspace = { name = "special:minimized" }
    app.origin = "omarchy-minimized-from-1"
  end
  windows = { app, window("B", 2, false), window("A", 0, false) }
  step(1, "2:A,B,app:1:2")
  step(1, "3:A,B,app:1:2")
  step(-1, "2:A,B,app:1:2")
  switch.finish(true)
end

windows = {window("A", 0, false), window("app", 1, true), window("B", 2, false), window("C", 3, false)}
step(1, "2:A,B,C,app:1:3")
step(1, "3:A,B,C,app:1:3")
step(1, "4:A,B,C,app:1:3")
switch.finish(true)

windows = {window("app", 0, true), window("A", 1, false), window("B", 2, false)}
step(1, "2:app,A,B:2:2")
switch.finish(true)

-- Only committing a tile in a mosaic should hide unpinned overlays.
local noop = function() end
hl.dsp.focus = noop
hl.dsp.window = {
  tag = noop, alter_zorder = noop,
  fullscreen = function(args) args.window.fullscreen = 0 end,
  move = function(args)
    assert(args.workspace == "special:minimized" and not args.window.pinned)
    args.window.workspace = { name = args.workspace }
  end,
}
local function commit()
  switch.step(1)
  switch.finish(false)
end
local chrome, vpn, pin = window("chrome", 0, true), window("vpn", 3, true), window("pin", 4, true)
chrome.fullscreen, pin.pinned = 1, true
windows = {chrome, window("A", 1, false), window("B", 2, false), vpn, pin}
commit()
assert(chrome.workspace.name == "special:minimized" and vpn.workspace.name == "special:minimized")
assert(pin.workspace.id == 1 and windows[2].workspace.id == 1 and windows[3].workspace.id == 1)
for _, tiles in ipairs({0, 1, 2}) do
  windows = {window("app", 0, true), window("vpn", 1, true)}
  for n = 1, tiles do table.insert(windows, window("tile"..n, n + 1, false)) end
  if tiles == 1 then windows[2].focus_history_id = 3 end
  commit()
  for _, w in ipairs(windows) do assert(w.workspace.id == 1) end
end

local focused
hl.dsp.focus = function(args) focused = args.window.address end
windows = {window("A", 0, true), window("B", 1, true), window("C", 2, true)}
switch.step(1)
local stale = pending
local old = tonumber(event:match(":(%d+)$"))
pending()
assert(focused == "B" and event == "kuraeow-switch:close")
switch.step(1)
local token = tonumber(event:match(":(%d+)$"))
stale()
switch.pick(old, 1)
held = true
pending()
assert(event ~= "kuraeow-switch:close")
switch.pick(token, 3)
assert(focused == "C" and event == "kuraeow-switch:close")
switch.finish(false)
assert(focused == "C")
