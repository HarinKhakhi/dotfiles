-- Volume and low-battery items.
local t = require("theme")

t.gap("status")
local volume = sbar.add("item", "volume", {
  position = "right",
  padding_left = 10, padding_right = 10,
  icon = { color = t.c.blue },
})
volume:subscribe("volume_change", function(env)
  local v = t.num(env.INFO) or 0
  local icon
  if v >= 60 then icon = "\u{F057E}"
  elseif v >= 30 then icon = "\u{F0580}"
  elseif v >= 1 then icon = "\u{F057F}"
  else icon = "\u{F0581}" end
  volume:set({ icon = icon, label = v .. "%" })
end)

-- Only visible when on battery and below THRESHOLD. Data: barstats' battery_update.
local THRESHOLD = 20
local battery = sbar.add("item", "battery", {
  position = "right",
  drawing = false,
  padding_left = 10, padding_right = 0,
  icon = { string = "\u{F243}", color = t.red },
  label = { color = t.red },
})
battery:subscribe("battery_update", function(env)
  local pct, ac = t.num(env.pct) or -1, t.num(env.ac) or 1
  if pct < 0 or ac == 1 or pct >= THRESHOLD then
    battery:set({ drawing = false })
  else
    battery:set({ drawing = true, label = pct .. "%" })
  end
end)

t.group("status", { "volume", "battery" })
