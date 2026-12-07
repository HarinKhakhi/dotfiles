-- App badges (Slack, Outlook): app icon always shown, red count pill only when
-- the Dock badge is set. Slack shows "•" for unreads without mentions.
-- barstats reads the badges in-process and sends badge_update when one changes.
local t = require("theme")

local base = {
  position = "right",
  padding_left = 4, padding_right = 4,
  icon = { width = 18, padding_left = 4, padding_right = 0,
           background = { drawing = true, image = { scale = 0.6 } } },
  label = { drawing = false, font = t.font(10), color = t.c.crust, y_offset = 8,
            padding_left = 4, padding_right = 4,
            background = { color = t.c.red, corner_radius = 7, height = 14, y_offset = 8 } },
}

t.gap("badges")

local apps = {
  -- Outer padding gives the pill room at its edges.
  { key = "outlook", bundle = "com.microsoft.Outlook", pad = { padding_right = 8 } },
  { key = "slack", bundle = "com.tinyspeck.slackmacgap", pad = { padding_left = 8 } },
}

for _, app in ipairs(apps) do
  local item = sbar.add("item", "badge." .. app.key, t.merge(t.merge(base, app.pad), {
    icon = { background = { image = { string = "app." .. app.bundle } } },
    click_script = "open -b " .. app.bundle,
  }))
  item:subscribe("badge_update", function(env)
    local label = t.str(env[app.key])
    if label == "" then
      item:set({ label = { drawing = false }, icon = { padding_right = 0 } })
    else
      item:set({ label = { drawing = true, string = label }, icon = { padding_right = -7 } })
    end
  end)
end

t.group("badges", { "badge.outlook", "badge.slack" })
