-- Left side: AeroSpace workspace, chevron, front app, in one pill.
local t = require("theme")

-- Active AeroSpace workspace. ~/.aerospace.toml triggers
-- aerospace_workspace_change with FOCUSED_WORKSPACE on every switch.
sbar.add("event", "aerospace_workspace_change")
local ws = sbar.add("item", "aerospace", {
  position = "left",
  icon = { drawing = false },
  padding_left = 6,
  background = { color = t.c.mauve, corner_radius = 6, height = 20 },
  label = { width = 24, align = "center", color = t.c.crust,
            padding_left = 7, padding_right = 7 },
})
ws:subscribe("aerospace_workspace_change", function(env)
  ws:set({ label = tostring(env.FOCUSED_WORKSPACE or "") })
end)
-- Once at startup, before the first switch.
sbar.exec("/opt/homebrew/bin/aerospace list-workspaces --focused", function(out)
  ws:set({ label = (tostring(out or ""):gsub("%s+$", "")) })
end)

sbar.add("item", "chevron", {
  position = "left",
  icon = { string = "\u{F054}", font = t.font(12), color = t.c.overlay0 },
  label = { drawing = false },
})

local front_app = sbar.add("item", "front_app", {
  position = "left",
  padding_right = 10,
  icon = { drawing = false },
})
front_app:subscribe("front_app_switched", function(env)
  front_app:set({ label = tostring(env.INFO or "") })
end)

t.group("left", { "aerospace", "chevron", "front_app" })
