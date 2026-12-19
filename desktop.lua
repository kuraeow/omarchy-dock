-- Window switching for the Omarchy dock. Keep the selection in Hyprland so
-- even a tap shorter than one shell frame activates the intended window.
local M = {}
local hidden = "special:minimized"
local marker = "kuraeow-desktop-"
local origin = "omarchy-minimized-from-"
local session

local function tag(w, value)
  hl.dispatch(hl.dsp.window.tag({ window = w, tag = value }))
end

local function move(w, target)
  hl.dispatch(hl.dsp.window.move({ window = w, workspace = target, follow = false }))
end

local function focus(w)
  hl.dispatch(hl.dsp.focus({ window = w }))
  hl.dispatch(hl.dsp.window.alter_zorder({ window = w, mode = "top" }))
end

local function workspace()
  local ws = hl.get_active_workspace()
  if ws and ws.id and ws.id > 0 then return tostring(ws.id) end
end

local function candidates(id, include_hidden)
  local list = {}
  for _, w in ipairs(hl.get_windows()) do
    local ws = w.workspace
    if ws and w.mapped and not w.hidden and
      (tostring(ws.id) == id or (include_hidden and ws.name == hidden and o.has_tag(w, origin .. id))) then
      table.insert(list, w)
    end
  end
  table.sort(list, function(a, b)
    local function rank(w)
      local n = w.focus_history_id
      return w.active and -1 or (n and n >= 0 and n or math.huge)
    end
    return rank(a) < rank(b)
  end)
  return list
end

local function clear_marks(w)
  for _, t in ipairs(w.tags or {}) do
    if t:sub(1, #marker) == marker then tag(w, "-" .. t) end
  end
end

-- An individual restore (including a click on the dock) leaves the batch.
hl.on("window.move_to_workspace", function(w, dest)
  if not w or not dest or dest.name == hidden then return end
  if not o.has_tag(w, marker .. "member") then return end
  local repin = o.has_tag(w, marker .. "pinned")
  local mode = o.has_tag(w, marker .. "maximized") and "maximized"
    or o.has_tag(w, marker .. "fullscreen") and "fullscreen"
  clear_marks(w)
  if repin or mode then
    hl.timer(function()
      if not w.mapped or not w.workspace or w.workspace.special then return end
      if mode then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = mode, action = "set", window = w }))
      elseif repin and not w.pinned then
        hl.dispatch(hl.dsp.window.pin({ window = w }))
      end
    end, { type = "oneshot", timeout = 1 })
  end
end)

function M.desktop()
  local id = workspace()
  if not id then return end
  local batch, active = {}, nil
  for _, w in ipairs(candidates(id, true)) do
    if w.workspace.name == hidden and o.has_tag(w, marker .. "member") then
      table.insert(batch, w)
      if o.has_tag(w, marker .. "focused") then active = w end
    end
  end
  if #batch > 0 then
    for i = #batch, 1, -1 do move(batch[i], id) end
    focus(active or batch[1])
    return
  end

  local windows = candidates(id, false)
  -- Move the focused window last to keep it first in the focus history.
  for i = #windows, 1, -1 do
    local w = windows[i]
    clear_marks(w)
    for _, t in ipairs(w.tags or {}) do
      if t:sub(1, #origin) == origin and t ~= origin .. id then tag(w, "-" .. t) end
    end
    tag(w, "+" .. origin .. id)
    tag(w, "+" .. marker .. "member")
    if w == windows[1] then tag(w, "+" .. marker .. "focused") end
    -- Only one window can own fullscreen on the shared hidden workspace.
    if (w.fullscreen or 0) > 0 then
      local mode = w.fullscreen == 1 and "maximized" or "fullscreen"
      tag(w, "+" .. marker .. mode)
      hl.dispatch(hl.dsp.window.fullscreen({ mode = mode, action = "unset", window = w }))
    end
    if w.pinned then
      tag(w, "+" .. marker .. "pinned")
      hl.dispatch(hl.dsp.window.pin({ window = w }))
    end
    move(w, hidden)
  end
  if #windows > 0 then hl.dispatch(hl.dsp.focus({ workspace = id })) end
end

local function emit(data)
  hl.dispatch(hl.dsp.event("kuraeow-switch:" .. data))
end

function M.finish(cancel)
  if not session then return end
  local s = session
  session = nil
  emit("close")
  if cancel or workspace() ~= s.id then return end
  for _, w in ipairs(candidates(s.id, true)) do
    if w.address == s.addresses[s.index] and w.stable_id == s.ids[s.index] then
      if w.workspace.name == hidden then move(w, s.id) end
      focus(w)
      return
    end
  end
end

function M.step(delta)
  local id = workspace()
  if not id then return end
  if not session or session.id ~= id then
    local s = { id = id, index = 0, addresses = {}, ids = {} }
    for i, w in ipairs(candidates(id, true)) do
      s.addresses[i], s.ids[i] = w.address, w.stable_id
      if w.active then s.index = i end
    end
    if #s.addresses == 0 then return end
    if s.index == 0 and delta < 0 then s.index = 1 end
    session = s
  end
  local s = session
  s.index = (s.index - 1 + delta) % #s.addresses + 1
  emit(s.index .. ":" .. table.concat(s.addresses, ","))
end

o.kuraeowDesktop = M
o.rebind("SUPER + D", "Show desktop / restore windows", M.desktop)
o.rebind("ALT + TAB", "Switch windows", function() M.step(1) end)
o.rebind("ALT + SHIFT + TAB", "Switch windows backwards", function() M.step(-1) end)
for _, key in ipairs({ "Alt_L", "Alt_R" }) do
  hl.bind(key, function() M.finish(false) end,
    { release = true, ignore_mods = true, non_consuming = true, transparent = true })
end
for _, chord in ipairs({ "ALT + Escape", "ALT + SHIFT + Escape" }) do
  hl.bind(chord, function() M.finish(true) end, { non_consuming = true })
end
