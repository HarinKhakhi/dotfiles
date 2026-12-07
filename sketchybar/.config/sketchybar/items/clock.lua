-- Date and time, as two pills (rightmost first):
--   [ (16:59) NY 06:29 ]   time: local time in a mauve chip, second zone dimmed
--   [ 12-06 (Sun) ]        date: local
-- The second zone's UTC offset comes from barstats' tz_update (system time-zone
-- database). To drop it, delete clock.tz here and SECOND_TZ in barstats.m.
local t = require("theme")

local TZ_NAME = "NY"   -- caption for barstats' SECOND_TZ

-- ---- Time pill (second zone is rightmost) ------------------------------------
local tz = sbar.add("item", "clock.tz", {
  position = "right", padding_left = 4, padding_right = 10,
  icon = { string = TZ_NAME, font = t.font(10), color = t.c.overlay0,
           padding_left = 0, padding_right = 5 },
  label = { font = t.font(12.5), color = t.c.subtext, padding_left = 0, padding_right = 0 },
})
-- Chip sits 3pt inside the pill's edge (pill is 28 tall, chip 22).
local local_time = sbar.add("item", "clock.local", {
  position = "right", padding_left = 3, padding_right = 4, update_freq = 1,
  icon = { drawing = false },
  label = { font = t.font(13), color = t.c.crust, padding_left = 10, padding_right = 10 },
  background = { color = t.c.mauve, corner_radius = 7, height = 22 },
})
t.group("time", { "clock.tz", "clock.local" })

-- ---- Date pill ------------------------------------------------------------------
t.gap("date")
local date = sbar.add("item", "clock.date", {
  position = "right", padding_left = 10, padding_right = 10,
  icon = { drawing = false },
  label = { font = t.font(12.5), padding_left = 0, padding_right = 0 },
})
t.group("date", { "clock.date" })

-- ---- Updates ----------------------------------------------------------------------
-- Ticks every second but only redraws when a shown string changes.
local tz_offset = nil
local shown = {}
local function put(item, key, value)
  if shown[key] ~= value then
    shown[key] = value
    item:set({ label = value })
  end
end

local function tick()
  local now = os.time()
  put(local_time, "local", os.date("%H:%M", now))
  put(date, "date", os.date("%m-%d (%a)", now))
  if tz_offset then put(tz, "tz", os.date("!%H:%M", now + tz_offset)) end
end

local_time:subscribe({ "routine", "forced", "system_woke" }, tick)
local_time:subscribe("tz_update", function(env)
  tz_offset = t.num(env.offset)
  tick()
end)
