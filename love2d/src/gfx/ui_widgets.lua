-- Immediate-Mode Pixel-Beveled UI Widgets for LÖVE2D (Buttons, Panels, Scroll Cards)
local P = require("src.gfx.palette")

local M = {}

local function point_in(mx, my, x, y, w, h)
  return mx >= x and mx <= x + w and my >= y and my <= y + h
end

function M.rect_bevel(x, y, w, h, bg, hi, sh, border)
  love.graphics.setColor(border or P.plumDark)
  love.graphics.rectangle("fill", x - 2, y - 2, w + 4, h + 4)
  love.graphics.setColor(bg or P.plumMid)
  love.graphics.rectangle("fill", x, y, w, h)
  love.graphics.setColor(hi or P.plumHi)
  love.graphics.rectangle("fill", x, y, w, 2)
  love.graphics.rectangle("fill", x, y, 2, h)
  love.graphics.setColor(sh or P.plumDark)
  love.graphics.rectangle("fill", x, y + h - 2, w, 2)
  love.graphics.rectangle("fill", x + w - 2, y, 2, h)
end

function M.parch_panel(x, y, w, h, dog_ear)
  M.rect_bevel(x, y, w, h, P.parchLight, { 1, 0.99, 0.95, 1 }, P.parchShade, P.plumDark)
  if dog_ear then
    love.graphics.setColor(P.bgOuter)
    love.graphics.polygon("fill", x - 2, y - 2, x + 16, y - 2, x - 2, y + 16)
    love.graphics.setColor(P.parchShade)
    love.graphics.polygon("fill", x + 16, y - 2, x + 16, y + 16, x - 2, y + 16)
    love.graphics.setColor(P.plumDark)
    love.graphics.line(x + 16, y - 2, x + 16, y + 16, x - 2, y + 16)
  end
end

-- Registers clickable hitboxes per frame in `ui.hits`
function M.begin_frame(ui, mx, my)
  ui.mx = mx
  ui.my = my
  ui.hits = {}
end

function M.button(ui, id, x, y, w, h, label, opts)
  opts = opts or {}
  local disabled = opts.disabled
  local active = opts.active
  local hovered = not disabled and point_in(ui.mx, ui.my, x, y, w, h)

  local bg = P.plumMid
  local hi = P.plumHi
  local sh = P.plumDark
  local fg = P.textLight
  if opts.style == "gold" or active then
    bg = P.gold; hi = P.goldLight; sh = P.goldDark; fg = P.ink
  elseif opts.style == "crimson" then
    bg = P.crimson; hi = { 1, 0.68, 0.59, 1 }; sh = P.crimsonDark; fg = { 1, 0.96, 0.88, 1 }
  elseif opts.style == "sky" then
    bg = P.sky; hi = { 0.74, 0.92, 1, 1 }; sh = P.skyDark; fg = P.ink
  elseif opts.style == "parch" then
    bg = P.parch; hi = P.parchLight; sh = P.parchShade; fg = P.ink
  end

  if hovered then
    bg = { math.min(1, bg[1] + 0.08), math.min(1, bg[2] + 0.08), math.min(1, bg[3] + 0.08), 1 }
  end
  if disabled then
    bg = { bg[1] * 0.55, bg[2] * 0.55, bg[3] * 0.55, 0.85 }
    fg = P.textDim
  end

  M.rect_bevel(x, y, w, h, bg, hi, sh, P.plumDark)
  love.graphics.setColor(fg)
  local font = love.graphics.getFont()
  local ty = y + math.floor((h - font:getHeight()) / 2)
  love.graphics.printf(label, x + 2, ty, w - 4, "center")

  if not disabled and opts.onClick then
    ui.hits[#ui.hits + 1] = { id = id, x = x, y = y, w = w, h = h, fn = opts.onClick }
  end
end

function M.hitbox(ui, id, x, y, w, h, fn)
  ui.hits[#ui.hits + 1] = { id = id, x = x, y = y, w = w, h = h, fn = fn }
end

function M.click(ui, mx, my)
  -- Reverse order so top-most modal buttons consume clicks first!
  for i = #ui.hits, 1, -1 do
    local h = ui.hits[i]
    if point_in(mx, my, h.x, h.y, h.w, h.h) then
      h.fn()
      return true
    end
  end
  return false
end

return M
