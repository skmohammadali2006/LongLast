-- Hanging Plum-Wood & Cream-Parchment 3x3 Slot Machine Cabinet Renderer (LÖVE2D)
local P = require("src.gfx.palette")
local hd = require("src.gfx.hd_assets")
local sprites = require("src.gfx.sprites")
local items = require("src.data.items")

local M = {}

function M.new()
  return {
    spinning = false,
    spinElapsed = 0,
    colStop = { 0.25, 0.43, 0.62 },
    leverPull = 0,
    leverDragging = false,
    flashTimer = 0,
    onFinish = nil,
    sparks = {},
  }
end

function M.trigger_spin(sv, on_finish)
  sv.spinning = true
  sv.spinElapsed = 0
  sv.leverPull = 1.0
  sv.onFinish = on_finish
end

function M.trigger_sparks(sv, matched_cells, x, y, w, h)
  sv.flashTimer = 0.95
  local win_x, win_y = x + 12, y + 48
  local win_w, win_h = w - 46, h - 82
  local col_w, cell_h = (win_w - 8) / 3, win_h / 3
  for _, idx in ipairs(matched_cells or {}) do
    local r = math.floor((idx - 1) / 3)
    local c = (idx - 1) % 3
    local cx = win_x + c * (col_w + 4) + col_w / 2
    local cy = win_y + r * cell_h + cell_h / 2
    for i = 1, 7 do
      local ang = math.random() * math.pi * 2
      local spd = 35 + math.random() * 65
      sv.sparks[#sv.sparks + 1] = {
        x = cx, y = cy, vx = math.cos(ang) * spd, vy = math.sin(ang) * spd - 20,
        life = 0.45 + math.random() * 0.25,
      }
    end
  end
end

function M.set_lever_pull(sv, val, dragging)
  sv.leverPull = math.max(0, math.min(1, val or 0))
  sv.leverDragging = dragging and true or false
end

function M.update(sv, dt)
  if not sv.leverDragging and sv.leverPull > 0 then sv.leverPull = math.max(0, sv.leverPull - dt * 3.8) end
  if sv.flashTimer > 0 then sv.flashTimer = math.max(0, sv.flashTimer - dt) end
  if sv.spinning then
    sv.spinElapsed = sv.spinElapsed + dt
    if sv.spinElapsed >= sv.colStop[3] then
      sv.spinning = false
      local cb = sv.onFinish
      sv.onFinish = nil
      if cb then cb() end
    end
  end
  local keep = {}
  for _, s in ipairs(sv.sparks) do
    s.x = s.x + s.vx * dt
    s.y = s.y + s.vy * dt
    s.vy = s.vy + 110 * dt
    s.life = s.life - dt
    if s.life > 0 then keep[#keep + 1] = s end
  end
  sv.sparks = keep
end

function M.draw(sv, ui, slot, x, y, w, h, cost_label, wild_mode, callbacks, modes)
  local body_w = w - 26
  local body_y = y + 20
  local body_h = h - 22
  local is_nudge = modes and modes.nudge
  local is_rotate = modes and modes.rotate

  -- Hanging straps
  love.graphics.setColor(0.42, 0.35, 0.39, 1)
  love.graphics.rectangle("fill", x + 26, y - 4, 6, 26)
  love.graphics.rectangle("fill", x + body_w - 32, y - 4, 6, 26)

  -- Cabinet housing (flashes gold on match!)
  local bg = sv.flashTimer > 0 and P.gold or (slot.overclockActive and { 0.50, 0.18, 0.15, 1 } or { 0.29, 0.23, 0.28, 1 })
  love.graphics.setColor(P.plumDark)
  love.graphics.rectangle("fill", x - 3, body_y - 3, body_w + 6, body_h + 6)
  love.graphics.setColor(bg)
  love.graphics.rectangle("fill", x, body_y, body_w, body_h)
  love.graphics.setColor(sv.flashTimer > 0 and P.goldLight or P.plumHi)
  love.graphics.rectangle("fill", x, body_y, body_w, 3)

  -- Original forged gear-crown emblem perched on top
  local em_x = x + body_w / 2
  love.graphics.setColor(P.plumDark); love.graphics.rectangle("fill", em_x - 22, body_y - 18, 44, 24)
  love.graphics.setColor(0.78, 0.72, 0.65, 1); love.graphics.rectangle("fill", em_x - 19, body_y - 15, 38, 18)
  love.graphics.setColor(P.gold); love.graphics.rectangle("fill", em_x - 9, body_y - 11, 18, 10)
  love.graphics.setColor(P.plumDark); love.graphics.rectangle("fill", em_x - 5, body_y - 8, 3, 3); love.graphics.rectangle("fill", em_x + 2, body_y - 8, 3, 3)

  -- Embedded cost plaque (clickable spin!)
  love.graphics.setColor(P.plumDark); love.graphics.rectangle("fill", em_x - 28, body_y + 6, 56, 17)
  love.graphics.setColor(slot.fortuneCharge >= 100 and P.sky or P.goldLight)
  love.graphics.printf(slot.fortuneCharge >= 100 and "WILD!" or (cost_label .. "g"), em_x - 28, body_y + 8, 56, "center")
  ui.hits[#ui.hits + 1] = { id = "plaque_spin", x = em_x - 28, y = body_y + 6, w = 56, h = 17, fn = callbacks.onSpin }

  -- Recessed 3-reel window
  local win_x, win_y = x + 10, body_y + 28
  local win_w, win_h = body_w - 20, body_h - 60
  local gap = 4
  local col_w = (win_w - gap * 2) / 3
  local cell_h = win_h / 3

  love.graphics.setColor(P.plumDark)
  love.graphics.rectangle("fill", win_x - 3, win_y - 3, win_w + 6, win_h + 6)

  local matched_set = {}
  if not sv.spinning and slot.lastEvaluation then
    for _, idx in ipairs(slot.lastEvaluation.matchedCells or {}) do matched_set[idx] = true end
  end

  for c = 0, 2 do
    local rx = win_x + c * (col_w + gap)
    love.graphics.setColor(0.86, 0.83, 0.78, 1)
    love.graphics.rectangle("fill", rx, win_y, col_w, win_h)
    love.graphics.setColor(0.16, 0.13, 0.15, 0.20)
    love.graphics.rectangle("fill", rx, win_y, col_w, 8)
    love.graphics.rectangle("fill", rx, win_y + win_h - 8, col_w, 8)
  end

  for idx = 1, 9 do
    local r = math.floor((idx - 1) / 3)
    local c = (idx - 1) % 3
    local cx = win_x + c * (col_w + gap)
    local cy = win_y + r * cell_h
    local locked = slot.locks[idx]
    local is_spin_col = sv.spinning and sv.spinElapsed < sv.colStop[c + 1] and not locked

    if matched_set[idx] then
      love.graphics.setColor(0.96, 0.82, 0.34, 0.55)
      love.graphics.rectangle("fill", cx + 2, cy + 2, col_w - 4, cell_h - 4)
    elseif locked then
      love.graphics.setColor(0.34, 0.74, 0.92, 0.36)
      love.graphics.rectangle("fill", cx + 2, cy + 2, col_w - 4, cell_h - 4)
    end

    local sym_id = slot.grid[idx]
    if is_spin_col then
      local k = (math.floor(sv.spinElapsed * 28) + idx) % #items.SYMBOL_ORDER + 1
      sym_id = items.SYMBOL_ORDER[k]
    end
    local hd_sym = hd.get_sprite(sym_id)
    if hd_sym then
      local sc = math.min((col_w * 0.86) / hd_sym.w, (cell_h * 0.86) / hd_sym.h)
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(hd_sym.img, hd_sym.quad, cx + (col_w - hd_sym.w * sc) / 2, cy + (cell_h - hd_sym.h * sc) / 2, 0, sc, sc)
    else
      local img = sprites.get(sym_id)
      local scale = math.min((col_w * 0.72) / img:getWidth(), (cell_h * 0.74) / img:getHeight())
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(img, cx + (col_w - img:getWidth() * scale) / 2, cy + (cell_h - img:getHeight() * scale) / 2, 0, scale, scale)
    end

    if wild_mode and sym_id ~= "wild" then
      love.graphics.setColor(0.75, 0.52, 0.99)
      love.graphics.setLineWidth(2.5)
      love.graphics.rectangle("line", cx + 2, cy + 2, col_w - 4, cell_h - 4)
    elseif is_nudge and not locked then
      love.graphics.setColor(0.22, 0.74, 0.97)
      love.graphics.setLineWidth(2)
      love.graphics.rectangle("line", cx + 2, cy + 2, col_w - 4, cell_h - 4)
    elseif is_rotate and not locked then
      love.graphics.setColor(P.gold)
      love.graphics.setLineWidth(2)
      love.graphics.rectangle("line", cx + 2, cy + 2, col_w - 4, cell_h - 4)
    end
    if locked then
      love.graphics.setColor(P.sky)
      love.graphics.print("L", cx + col_w - 11, cy + 2)
    end

    ui.hits[#ui.hits + 1] = { id = "cell_" .. idx, x = cx, y = cy, w = col_w, h = cell_h, fn = function() callbacks.onCell(idx) end }
  end

  -- 3 Integrated ▼ Nudge arrows directly under reels
  local ay = win_y + win_h + 6
  for c = 0, 2 do
    local ax = win_x + c * (col_w + gap)
    love.graphics.setColor(is_nudge and { 0.22, 0.74, 0.97, 1 } or P.plumDark); love.graphics.rectangle("fill", ax - 1, ay - 1, col_w + 2, 22)
    love.graphics.setColor(is_nudge and { 0.05, 0.28, 0.44, 1 } or { 0.20, 0.16, 0.20, 1 }); love.graphics.rectangle("fill", ax, ay, col_w, 20)
    love.graphics.setColor(sv.flashTimer > 0 and P.gold or is_nudge and { 0.88, 0.96, 1.0, 1 } or { 0.56, 0.48, 0.52, 1 })
    love.graphics.polygon("fill", ax + col_w / 2 - 7, ay + 6, ax + col_w / 2 + 7, ay + 6, ax + col_w / 2, ay + 15)
    local col_idx = c + 1
    ui.hits[#ui.hits + 1] = { id = "nudge_" .. col_idx, x = ax, y = ay, w = col_w, h = 20, fn = function() callbacks.onNudge(col_idx) end }
  end

  -- Classic steel arm + round ruby pull lever (thumb-friendly & draggable!)
  local lx = x + body_w + 4
  local base_y = body_y + body_h * 0.56
  local knob_y = math.max(body_y + 12, math.min(body_y + body_h - 14, base_y - 54 + sv.leverPull * 88))
  love.graphics.setColor(0.10, 0.08, 0.12, 1); love.graphics.rectangle("fill", lx + 2, body_y + 10, 7, body_h - 22)
  love.graphics.setColor(P.plumDark); love.graphics.rectangle("fill", lx - 2, base_y - 10, 9, 22)
  love.graphics.setColor(0.86, 0.83, 0.78, 1); love.graphics.rectangle("fill", lx + 3, math.min(base_y, knob_y), 5, math.abs(base_y - knob_y) + 4)
  if sv.leverDragging or slot.fortuneCharge >= 100 then
    love.graphics.setColor(slot.fortuneCharge >= 100 and P.sky or P.gold)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", lx + 6, knob_y, 15)
  end
  love.graphics.setColor(P.plumDark); love.graphics.circle("fill", lx + 6, knob_y, 13)
  love.graphics.setColor(slot.fortuneCharge >= 100 and P.sky or { 0.76, 0.18, 0.18, 1 }); love.graphics.circle("fill", lx + 6, knob_y, 10)
  love.graphics.setColor(1, 0.62, 0.54, 1); love.graphics.rectangle("fill", lx + 2, knob_y - 5, 4, 4)
  -- Idle downward chevron cue beneath handle
  if not sv.spinning and not sv.leverDragging then
    local cy = math.min(body_y + body_h - 4, knob_y + 18)
    love.graphics.setColor(slot.fortuneCharge >= 100 and P.sky or P.gold)
    love.graphics.polygon("fill", lx + 1, cy - 3, lx + 11, cy - 3, lx + 6, cy + 3)
  end
  sv.leverRect = { x = lx - 8, y = body_y, w = 36, h = body_h, baseY = base_y }
  ui.hits[#ui.hits + 1] = { id = "lever", x = lx - 8, y = body_y, w = 36, h = body_h, fn = callbacks.onSpin }

  -- Sparks
  if love.graphics.setLineWidth then love.graphics.setLineWidth(1) end
  for _, sp in ipairs(sv.sparks) do
    love.graphics.setColor(1, 0.92, 0.48, math.min(1, sp.life * 2))
    love.graphics.rectangle("fill", sp.x, sp.y, 4, 4)
  end
end

return M
