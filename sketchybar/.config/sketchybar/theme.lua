-- Shared fonts, colors and small helpers for the item modules.
local M = {}

M.font_family = "MesloLGM Nerd Font"
function M.font(size)
  return M.font_family .. ":Bold:" .. string.format("%.1f", size)
end

-- Catppuccin Mocha (https://catppuccin.com/palette).
M.c = {
  crust    = 0xff11111b,
  mantle   = 0xff181825,
  base     = 0xff1e1e2e,
  surface1 = 0xff45475a,
  overlay0 = 0xff6c7086,
  text     = 0xffcdd6f4,
  subtext  = 0xffa6adc8,
  mauve    = 0xffcba6f7,
  blue     = 0xff89b4fa,
  peach    = 0xfffab387,
  red      = 0xfff38ba8,
}

-- Role names used by the item modules.
M.white = M.c.text      -- normal text
M.orange = M.c.peach    -- CPU/MEM high
M.red = M.c.red         -- low battery
M.soon = M.c.peach      -- meeting within 5 min
M.warn = M.c.red        -- calendar sign-in expired

-- Style B2: each group sits in a filled, bordered pill on a transparent bar.
M.pill = {
  background = { color = M.c.mantle, border_color = M.c.surface1, border_width = 1,
                 corner_radius = 9, height = 28 },
}
M.GAP = 6

-- Wrap items (by name) in one pill. The pill only draws around members that
-- are currently drawn.
function M.group(name, members)
  return sbar.add("bracket", "group." .. name, members, M.pill)
end

-- Empty item that separates two pills on the right side. Modules whose
-- group can hide toggle their gap with it so hidden groups leave no gap.
function M.gap(name, drawing)
  return sbar.add("item", "gap." .. name, {
    position = "right", width = M.GAP, drawing = drawing ~= false,
    padding_left = 0, padding_right = 0,
    icon = { drawing = false }, label = { drawing = false },
  })
end

-- Deep merge: returns a new table with b's keys layered over a's.
function M.merge(a, b)
  local out = {}
  for k, v in pairs(a or {}) do
    out[k] = type(v) == "table" and M.merge(v, {}) or v
  end
  for k, v in pairs(b or {}) do
    if type(v) == "table" and type(out[k]) == "table" then
      out[k] = M.merge(out[k], v)
    else
      out[k] = v
    end
  end
  return out
end

-- Event values can arrive as numbers or strings; normalise.
function M.num(v) return tonumber(tostring(v or "")) end
function M.str(v) return v == nil and "" or tostring(v) end

return M
