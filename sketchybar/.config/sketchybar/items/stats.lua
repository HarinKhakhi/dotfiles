-- CPU and memory: shown only when high. Each is a small caption over a larger
-- value: <name>_cap has width=0 and overlays the value item, shifted up.
-- Data comes from barstats (cpu_update every 5 s, mem_update every 15 s).
--
-- CPU stays visible for HOLD seconds after the last high reading; a thin bar
-- under the value (cpu_bar) shrinks to zero as that time runs out.
-- Clicking CPU toggles a popup of the top processes. That popup is the only
-- thing here that starts a process (ps, which needs its setuid bit to see
-- other users' processes), and only while it is open.
local t = require("theme")

local CPU_THRESHOLD = 80   -- show at or above this
local CPU_HIGH = 80        -- orange at or above this
local HOLD = 30
local BAR_W = 40
local ROWS = 6
local MEM_THRESHOLD = 15   -- show when free% is at or below this
local MEM_HIGH_FREE = 15   -- orange when free% is at or below this

local cap = {
  position = "right", drawing = false, width = 0, y_offset = 10,
  icon = { drawing = false },
  label = { font = t.font(9), width = 40, align = "center", padding_left = 0, padding_right = 0 },
}
local val = {
  position = "right", drawing = false, y_offset = -5,
  icon = { drawing = false },
  label = { font = t.font(15), width = 40, align = "center", padding_left = 0, padding_right = 0 },
}

-- The pill's gap shows while either CPU or MEM is shown.
local gap = t.gap("stats", false)
local cpu_on, mem_on = false, false
local function sync_gap() gap:set({ drawing = cpu_on or mem_on }) end

-- ---- CPU -------------------------------------------------------------------
local cpu_cap = sbar.add("item", "cpu_cap", t.merge(cap, { label = { string = "CPU" } }))
local cpu_bar = sbar.add("item", "cpu_bar", {
  position = "right", drawing = false, width = 0, y_offset = -12,  -- inside the pill
  icon = { drawing = false },
  label = { string = "", width = BAR_W, padding_left = 0, padding_right = 0,
            background = { drawing = true, height = 2, corner_radius = 1, color = t.c.overlay0 } },
})
local cpu = sbar.add("item", "cpu", t.merge(val, {
  popup = { align = "right", height = 22, y_offset = 4,
            background = { color = t.c.mantle, corner_radius = 9,
                           border_width = 1, border_color = t.c.surface1 } },
}))

local rows = {}
for i = 1, ROWS do
  rows[i] = sbar.add("item", "cpu.p" .. i, {
    position = "popup.cpu",
    icon = { drawing = false },
    label = { string = "", font = t.font(12), align = "left", width = 240 },
    background = { height = 20 },
  })
end

local used = nil         -- last reading
local last_high = 0      -- os.time() of the last reading >= CPU_THRESHOLD
local counting = false   -- countdown animation running
local open = false       -- popup state

local function show()
  local color = used >= CPU_HIGH and t.orange or t.white
  cpu_cap:set({ drawing = true, label = { color = color } })
  cpu:set({ drawing = true, label = { string = used .. "%", color = color } })
  cpu_on = true
  sync_gap()
end

local function fill_popup()
  sbar.exec("ps -Aceo %cpu,comm -r", function(out)
    local i = 0
    for line in tostring(out or ""):gmatch("[^\n]+") do
      local pct, name = line:match("^%s*([%d%.]+)%s+(.+)$")
      if pct then
        i = i + 1
        if i > ROWS then break end
        rows[i]:set({ label = string.format("%5s%%  %s", pct, name:sub(1, 22)) })
      end
    end
  end)
end

local function refresh()
  if not used then return end
  local now = os.time()
  if used >= CPU_THRESHOLD then
    last_high = now
    counting = false
    show()
    cpu_bar:set({ drawing = true, label = { width = BAR_W } })
  else
    local left = last_high + HOLD - now
    -- Readings land every ~5 s, so treat <2 s left as expired.
    if left >= 2 then
      show()
      if not counting then
        counting = true
        cpu_bar:set({ drawing = true, label = { width = BAR_W * left // HOLD } })
        sbar.animate("linear", left * 60, function()
          cpu_bar:set({ label = { width = 0 } })
        end)
      end
    else
      counting = false
      cpu_bar:set({ drawing = false })
      if open then show() else
        cpu:set({ drawing = false })
        cpu_cap:set({ drawing = false })
        cpu_on = false
        sync_gap()
      end
    end
  end
  if open then fill_popup() end
end

local function set_open(state)
  open = state
  cpu:set({ popup = { drawing = state } })
  if used then refresh() elseif state then fill_popup() end
end

cpu:subscribe("cpu_update", function(env)
  used = t.num(env.total) or used
  refresh()
end)
cpu:subscribe({ "front_app_switched", "aerospace_workspace_change" }, function()
  if open then set_open(false) end
end)
local function toggle() set_open(not open) end
cpu:subscribe("mouse.clicked", toggle)
cpu_cap:subscribe("mouse.clicked", toggle)
for i = 1, ROWS do rows[i]:subscribe("mouse.clicked", toggle) end

-- ---- Memory ------------------------------------------------------------------
local mem_cap = sbar.add("item", "memory_cap", t.merge(cap, { label = { string = "MEM" } }))
local mem = sbar.add("item", "memory", t.merge(val, { padding_left = 8 }))
mem:subscribe("mem_update", function(env)
  local free = t.num(env.free)
  if not free or free > MEM_THRESHOLD then
    mem:set({ drawing = false })
    mem_cap:set({ drawing = false })
    mem_on = false
    sync_gap()
    return
  end
  local color = free <= MEM_HIGH_FREE and t.orange or t.white
  mem_cap:set({ drawing = true, label = { color = color } })
  mem:set({ drawing = true, label = { string = (100 - free) .. "%", color = color } })
  mem_on = true
  sync_gap()
end)

t.group("stats", { "cpu_cap", "cpu_bar", "cpu", "memory_cap", "memory" })
