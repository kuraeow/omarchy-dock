-- Run with lua tests/desktop.lua from the repository root.
local windows, event
o = { rebind = function() end, has_tag = function(w, tag) return w.origin == tag end }
hl = {
  bind = function() end, on = function() end,
  get_active_workspace = function() return { id = 1 } end,
  get_windows = function() return windows end,
  dsp = { event = function(data) return data end },
  dispatch = function(data) event = data end,
}
dofile("desktop.lua")
local switch = o.kuraeowDesktop
local function window(name, rank, floating)
  return { address = name, focus_history_id = rank, active = rank == 0,
    mapped = true, floating = floating, workspace = { id = 1, name = "1" } }
end
local function step(delta, expected)
  switch.step(delta)
  assert(event == "kuraeow-switch:" .. expected, event)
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
