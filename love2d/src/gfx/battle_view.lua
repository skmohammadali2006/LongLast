-- Studio HD Arena & Character Renderer (loads real assets/*.jpg + chroma-key HD sprites + CoverFx + Animated Emotes + Cinema Fire!)
local P = require("src.gfx.palette")
local sprites = require("src.gfx.sprites")
local hd = require("src.gfx.hd_assets")
local content = require("src.data.content")
local units_mod = require("src.core.units")

local M = {}

function M.new()
  return {
    time = 0, shake = 0, beamTimer = 0, beamX = 0, beamCol = P.gold,
    shakeEnabled = true, popupsEnabled = true,
    particles = {}, popups = {}, lightnings = {}, pillars = {}, fires = {}, fireBlasts = {}, lasers = {}, gems = {}, emotes = {}, slashes = {}, clashes = {},
  }
end

function M.add_slash(bv, x, y, dir, color)
  bv.slashes[#bv.slashes + 1] = { x = x, y = y, dir = dir or 1, color = color or P.gold, life = 0.26, maxLife = 0.26 }
  if #bv.slashes > 14 then table.remove(bv.slashes, 1) end
  M.burst(bv, x, y, color or P.goldLight, 6)
end

function M.add_clash(bv, x, y, color)
  bv.clashes = bv.clashes or {}
  bv.clashes[#bv.clashes + 1] = { x = x, y = y, color = color or P.goldLight, life = 0.28, maxLife = 0.28 }
  if #bv.clashes > 12 then table.remove(bv.clashes, 1) end
  M.burst(bv, x, y - 8, { 1.0, 0.96, 0.72 }, 9)
  M.burst(bv, x, y - 8, { 1.0, 0.62, 0.18 }, 6)
end

function M.add_fire_blast(bv, x, y, radius)
  local r = math.min(20, (radius or 18) * 0.38)
  bv.fireBlasts[#bv.fireBlasts + 1] = { x = x, y = y, radius = r, life = 0.24, maxLife = 0.24, seed = math.random() * 12 }
  if #bv.fireBlasts > 4 then table.remove(bv.fireBlasts, 1) end
  M.burst(bv, x, y, { 1.0, 0.78, 0.26 }, 2)
  M.burst(bv, x, y, { 0.94, 0.34, 0.16 }, 2)
end

function M.add_emote(bv, col, row, emote_obj, owner_uid, px, py)
  local id = emote_obj and emote_obj.id or "emote_gg"
  local c = tonumber(col) or 1.5
  local r = tonumber(row) or 1.0
  local accent = (emote_obj and emote_obj.accent) or { 0.96, 0.62, 0.04 }
  bv.emotes[#bv.emotes + 1] = {
    id = id, col = c, row = r, ownerUid = owner_uid,
    label = (emote_obj and emote_obj.label) or "GG!",
    glyph = (emote_obj and emote_obj.glyph) or "star",
    bg = (emote_obj and emote_obj.bg) or { 1.0, 0.95, 0.78 },
    border = (emote_obj and emote_obj.border) or { 0.85, 0.47, 0.02 },
    accent = accent,
    life = 2.6, maxLife = 2.6,
  }
  if #bv.emotes > 6 then table.remove(bv.emotes, 1) end
  if id == "emote_boom" then bv.shake = math.max(bv.shake, 7)
  elseif id == "emote_charge" then bv.shake = math.max(bv.shake, 3.5)
  elseif id == "emote_hold" then bv.shake = math.max(bv.shake, 2.5) end
  if px and py then
    M.burst(bv, px, py - 14, accent, 14)
    if id == "emote_boom" then
      M.add_fire_blast(bv, px, py - 6, 40)
    end
  end
end

local function get_emote_for(bv, uid)
  if not uid then return nil end
  for i = #bv.emotes, 1, -1 do
    if bv.emotes[i].ownerUid == uid then return bv.emotes[i] end
  end
  return nil
end

local function get_emote_pose(em)
  if not em then return 0, 0, 0, 1, 1 end
  local t = math.max(0, em.maxLife - em.life)
  local fade = em.life < 0.35 and math.max(0, em.life / 0.35) or 1
  if em.id == "emote_gg" then
    local hop = math.sin(math.min(1, t / 0.42) * math.pi)
    return 0, -hop * 16, math.sin(t * 14) * 0.10 * fade, 1, 1 + hop * 0.14
  elseif em.id == "emote_charge" then
    local lp = (t > 0.12 and t < 0.56) and math.sin(((t - 0.12) / 0.44) * math.pi) or 0
    return lp * 24, -lp * 4, lp * 0.22, 1 + lp * 0.12, 1 - lp * 0.08
  elseif em.id == "emote_hold" then
    local slam = t < 0.12 and (t / 0.12) or math.max(0, 1 - (t - 0.12) / 0.5)
    return math.sin(t * 60) * 3 * slam, slam * 5, 0, 1 + slam * 0.16, 1 - slam * 0.14
  elseif em.id == "emote_nice" then
    return 0, -math.abs(math.sin(t * 11)) * 12 * fade, math.sin(t * 20) * 0.18 * fade, 1, 1
  elseif em.id == "emote_crown" then
    local lift = t < 0.3 and (t / 0.3) or fade
    return 0, -lift * 14 + math.sin(t * 5) * 3, math.sin(t * 2.5) * 0.05 * lift, 1 + 0.06 * lift, 1 + 0.06 * lift
  elseif em.id == "emote_laugh" then
    return 0, -math.abs(math.sin(t * 22)) * 6 * fade, -0.12 * fade + math.sin(t * 22) * 0.16 * fade, 1.04, 0.96
  elseif em.id == "emote_boom" then
    local arc = t < 0.45 and math.sin((t / 0.45) * math.pi) or 0
    return -arc * 8, -arc * 22, -arc * 0.28, 1 + arc * 0.2, 1 + arc * 0.2
  elseif em.id == "emote_ez" then
    if t < 0.55 then
      local sp = t / 0.55
      return 0, -math.sin(sp * math.pi) * 16, sp * math.pi * 2, 1, 1
    end
    return 0, -math.sin(t * 6) * 2 * fade, -0.10 * fade, 1, 1
  elseif em.id == "emote_cold" then
    return math.sin(t * 52) * 2.6 * fade, -math.sin(t * 3.5) * 2.5 * fade, math.sin(t * 28) * 0.05 * fade, 1, 1
  elseif em.id == "emote_rip" then
    local slump = t < 0.35 and (t / 0.35) or fade
    return 0, slump * 7, -0.75 * slump, 1, 1
  end
  return 0, 0, 0, 1, 1
end

local function draw_fire(time, x, y, r, seed, alpha)
  local a = (alpha or 1) * 0.42
  local sr = math.max(2.2, math.min(6.0, r * 0.38))
  local pulse = 0.75 + 0.25 * math.sin(time * 10 + seed * 1.9)
  local sway = math.sin(time * 9 + seed * 1.7) * sr * 0.28
  love.graphics.setBlendMode("add")
  love.graphics.setColor(0.96, 0.42, 0.08, 0.16 * pulse * a)
  love.graphics.circle("fill", x, y - sr * 0.2, sr * 1.35)
  local fh = sr * (1.4 + pulse * 0.3)
  love.graphics.setColor(0.95, 0.34, 0.06, 0.62 * a)
  love.graphics.polygon("fill", x - sr * 0.55, y + sr * 0.1, x + sway, y - fh, x + sr * 0.55, y + sr * 0.1)
  love.graphics.setColor(1.0, 0.84, 0.28, 0.68 * a)
  love.graphics.ellipse("fill", x + sway * 0.3, y - sr * 0.22, sr * 0.26, sr * 0.42)
  local ep = (time * 1.4 + seed) % 1
  love.graphics.setColor(1.0, 0.82, 0.28, (1 - ep) * a * 0.9)
  love.graphics.circle("fill", x + math.sin(seed + time * 6) * sr * 0.6, y - ep * sr * 2.2, 1.3)
  love.graphics.setBlendMode("alpha")
end

function M.body_y(py, is_boss)
  return py - (is_boss and 30 or 18)
end

local function body_offset_y(is_boss)
  return is_boss and -30 or -18
end

function M.add_fire(bv, x, y, dur)
  local d = math.min(0.85, dur or 0.85)
  bv.fires[#bv.fires + 1] = { x = x + (math.random() - 0.5) * 10, y = y + (math.random() - 0.5) * 4, life = d, maxLife = d, seed = math.random() * 10 }
  if #bv.fires > 3 then table.remove(bv.fires, 1) end
end

function M.add_laser(bv, x1, y1, x2, y2, color)
  bv.lasers[#bv.lasers + 1] = { x1 = x1, y1 = y1, x2 = x2, y2 = y2, color = color or P.crimson, life = 0.28, maxLife = 0.28 }
end

function M.add_gem(bv, x, y)
  local cols = { P.sky, P.jade, P.crimson, P.gold }
  bv.gems[#bv.gems + 1] = { x = x, y = y, vy = -52, gy = y + 10, color = cols[math.random(#cols)], life = 5.0 }
  if #bv.gems > 18 then table.remove(bv.gems, 1) end
end

function M.add_lightning(bv, x1, y1, x2, y2, color)
  local pts = { x1, y1 - 42 }
  for i = 1, 5 do
    local t = i / 6
    pts[#pts + 1] = x1 + (x2 - x1) * t + (math.random() - 0.5) * 24
    pts[#pts + 1] = (y1 - 42) + (y2 - (y1 - 42)) * t + (math.random() - 0.5) * 14
  end
  pts[#pts + 1] = x2; pts[#pts + 1] = y2
  bv.lightnings[#bv.lightnings + 1] = { pts = pts, color = color or P.violet, life = 0.34, maxLife = 0.34 }
end

function M.add_pillar(bv, px, py, color)
  bv.pillars[#bv.pillars + 1] = { x = px, y = py, color = color or P.crimson, life = 0.45, maxLife = 0.45 }
end

function M.trigger_beam(bv, col_px, color)
  bv.beamX = col_px
  bv.beamCol = color or P.gold
  bv.beamTimer = 0.85
end

function M.burst(bv, x, y, color, count)
  for _ = 1, (count or 10) do
    local a = math.random() * math.pi * 2
    local v = 35 + math.random() * 80
    bv.particles[#bv.particles + 1] = {
      x = x, y = y, vx = math.cos(a) * v, vy = math.sin(a) * v - 25,
      life = 0.45 + math.random() * 0.2, color = color or P.gold,
    }
  end
end

function M.popup(bv, x, y, text, color, big)
  if not bv.popupsEnabled then return end
  bv.popups[#bv.popups + 1] = { x = x, y = y - 24, vy = -34, text = text, color = color or P.goldLight, big = big, life = 0.85 }
end

function M.update(bv, dt, allow_shake)
  bv.time = bv.time + dt
  if bv.shake > 0 then bv.shake = math.max(0, bv.shake - dt * 26) end
  if not allow_shake or not bv.shakeEnabled then bv.shake = 0 end
  if bv.beamTimer > 0 then bv.beamTimer = math.max(0, bv.beamTimer - dt) end
  local pk = {}
  for _, p in ipairs(bv.particles) do
    p.x = p.x + p.vx * dt; p.y = p.y + p.vy * dt; p.vy = p.vy + 120 * dt; p.life = p.life - dt
    if p.life > 0 then pk[#pk + 1] = p end
  end
  bv.particles = pk
  local fbk = {}
  for _, b in ipairs(bv.fireBlasts) do b.life = b.life - dt; if b.life > 0 then fbk[#fbk + 1] = b end end
  bv.fireBlasts = fbk
  local emk = {}
  for _, em in ipairs(bv.emotes) do em.life = em.life - dt; if em.life > 0 then emk[#emk + 1] = em end end
  bv.emotes = emk
  local slk = {}
  for _, s in ipairs(bv.slashes or {}) do s.life = s.life - dt; if s.life > 0 then slk[#slk + 1] = s end end
  bv.slashes = slk
  local clk = {}
  for _, c in ipairs(bv.clashes or {}) do c.life = c.life - dt; if c.life > 0 then clk[#clk + 1] = c end end
  bv.clashes = clk
  local pp = {}
  for _, p in ipairs(bv.popups) do
    p.y = p.y + p.vy * dt; p.vy = p.vy * 0.92; p.life = p.life - dt
    if p.life > 0 then pp[#pp + 1] = p end
  end
  bv.popups = pp
  local lk = {}
  for _, l in ipairs(bv.lightnings) do l.life = l.life - dt; if l.life > 0 then lk[#lk + 1] = l end end
  bv.lightnings = lk
  local plk = {}
  for _, p in ipairs(bv.pillars) do p.life = p.life - dt; if p.life > 0 then plk[#plk + 1] = p end end
  bv.pillars = plk
  local fk = {}
  for _, f in ipairs(bv.fires) do f.life = f.life - dt; if f.life > 0 then fk[#fk + 1] = f end end
  bv.fires = fk
  local lsk = {}
  for _, l in ipairs(bv.lasers) do l.life = l.life - dt; if l.life > 0 then lsk[#lsk + 1] = l end end
  bv.lasers = lsk
  local gk = {}
  for _, g in ipairs(bv.gems) do
    g.life = g.life - dt
    if g.y < g.gy or g.vy < 0 then g.y = g.y + g.vy * dt; g.vy = g.vy + 180 * dt; if g.y > g.gy then g.y = g.gy; g.vy = 0 end end
    if g.life > 0 then gk[#gk + 1] = g end
  end
  bv.gems = gk
end

local function draw_tree(x, by, s, dark, mid, light)
  love.graphics.setColor(0.42, 0.30, 0.23, 1)
  love.graphics.rectangle("fill", x + 10 * s, by - 24 * s, 8 * s, 26 * s)
  love.graphics.setColor(dark)
  love.graphics.rectangle("fill", x, by - 44 * s, 30 * s, 18 * s)
  love.graphics.rectangle("fill", x + 5 * s, by - 56 * s, 22 * s, 14 * s)
  love.graphics.setColor(mid)
  love.graphics.rectangle("fill", x + 2 * s, by - 46 * s, 24 * s, 12 * s)
  love.graphics.rectangle("fill", x + 7 * s, by - 58 * s, 18 * s, 12 * s)
  love.graphics.setColor(light)
  love.graphics.rectangle("fill", x + 6 * s, by - 56 * s, 10 * s, 5 * s)
end

local function draw_biome(biome_id, x, y, w, h, lane_top, lane_bot, time)
  local bg_img = hd.get_bg(biome_id)
  if bg_img then
    hd.draw_cover(bg_img, x, y, w, h, 1)
    -- Subtle biome-tuned atmospheric glaze & Frostveil snow!
    if biome_id == "frozen_kingdom" or biome_id == "frostveil_citadel" then
      love.graphics.setColor(0.86, 0.96, 1.0, 0.72)
      for i = 0, 26 do
        local sx = x + ((i * 53 + (time or 0) * (16 + (i % 3) * 12)) % w)
        local sy = y + ((i * 37 + (time or 0) * (24 + (i % 4) * 14)) % h)
        love.graphics.circle("fill", sx, sy, 1.4 + (i % 3) * 0.7)
      end
    elseif biome_id == "volcanic_lands" or biome_id == "redrock_canyon" or biome_id == "obsidian_caldera" then
      love.graphics.setBlendMode("add")
      for i = 0, (biome_id == "obsidian_caldera" and 22 or 12) do
        local ex = x + ((i * 71 + math.sin((time or 0) * 1.4 + i) * 18) % w)
        local ey = y + h - (((i * 29 + (time or 0) * (26 + (i % 3) * 14)) % h))
        love.graphics.setColor(1.0, biome_id == "obsidian_caldera" and 0.44 or 0.56, 0.14, 0.62)
        love.graphics.circle("fill", ex, ey, biome_id == "obsidian_caldera" and 2.1 or 1.8)
      end
      love.graphics.setBlendMode("alpha")
    elseif biome_id == "sky_citadel" then
      love.graphics.setColor(1.0, 0.98, 0.88, 0.62)
      for i = 0, 14 do
        local wx = x + ((i * 83 + (time or 0) * (28 + (i % 3) * 10)) % w)
        local wy = y + ((i * 41 + math.sin((time or 0) * 1.8 + i) * 12) % h)
        love.graphics.ellipse("fill", wx, wy, 4.5, 1.5)
      end
    elseif biome_id == "sunken_sanctum" then
      love.graphics.setBlendMode("add")
      for i = 0, 18 do
        local bx = x + ((i * 59 + math.sin((time or 0) * 1.2 + i) * 10) % w)
        local by = y + h - (((i * 37 + (time or 0) * (18 + (i % 3) * 8)) % h))
        love.graphics.setColor(0.28, 0.92, 0.86, 0.48)
        love.graphics.circle("line", bx, by, 2.2 + (i % 3) * 0.9)
      end
      love.graphics.setBlendMode("alpha")
    elseif biome_id == "starlight_nexus" then
      love.graphics.setBlendMode("add")
      for i = 0, 24 do
        local sx = x + ((i * 67 + (time or 0) * 6) % w)
        local sy = y + ((i * 43) % h)
        local tw = 0.35 + 0.65 * math.sin((time or 0) * 3.2 + i)
        love.graphics.setColor(i % 2 == 0 and 0.78 or 1.0, i % 2 == 0 and 0.56 or 0.92, i % 2 == 0 and 1.0 or 0.62, 0.70 * tw)
        love.graphics.circle("fill", sx, sy, 1.4 + (i % 2) * 0.7)
      end
      love.graphics.setBlendMode("alpha")
    else
      love.graphics.setBlendMode("add")
      love.graphics.setColor(1.0, 0.92, 0.65, 0.06)
      love.graphics.polygon("fill", x + w * 0.62, y, x + w * 0.84, y, x + w * 0.56, y + h, x + w * 0.34, y + h)
      love.graphics.setBlendMode("alpha")
    end
    return
  end
  local b = content.BIOMES[biome_id] or content.BIOMES.ancient_forest
  love.graphics.setColor(b.sky)
  love.graphics.rectangle("fill", x, y, w, lane_top - y)

  if biome_id == "ancient_forest" then
    love.graphics.setColor(0.95, 0.78, 0.42, 1)
    love.graphics.circle("fill", x + w * 0.52, lane_top - 10, 48)
    love.graphics.setColor(0.97, 0.98, 0.99, 1)
    love.graphics.rectangle("fill", x + w * 0.08, lane_top - 52, w * 0.84, 34)
    love.graphics.rectangle("fill", x + w * 0.26, lane_top - 68, w * 0.48, 28)
    love.graphics.setColor(0.35, 0.51, 0.29, 1)
    for gx = 0, w - 12, 24 do
      love.graphics.rectangle("fill", x + gx, lane_top - 14 - (gx % 12), 26, 20)
    end
    draw_tree(x + 8, lane_top + 4, 1.8, { 0.23, 0.37, 0.24 }, { 0.37, 0.55, 0.31 }, { 0.55, 0.72, 0.41 })
    draw_tree(x + w - 68, lane_top + 6, 1.8, { 0.23, 0.37, 0.24 }, { 0.37, 0.55, 0.31 }, { 0.55, 0.72, 0.41 })
  elseif biome_id == "frozen_kingdom" then
    love.graphics.setColor(0.92, 0.97, 1.0, 1)
    love.graphics.circle("fill", x + w * 0.60, lane_top - 14, 36)
    love.graphics.setColor(0.36, 0.46, 0.56, 1)
    love.graphics.rectangle("fill", x + w * 0.06, lane_top - 78, 56, 80)
    love.graphics.rectangle("fill", x + w * 0.78, lane_top - 86, 62, 88)
    love.graphics.setColor(0.85, 0.93, 0.98, 1)
    love.graphics.rectangle("fill", x + w * 0.06, lane_top - 78, 56, 8)
    love.graphics.rectangle("fill", x + w * 0.78, lane_top - 86, 62, 8)
  elseif biome_id == "volcanic_lands" then
    love.graphics.setColor(0.62, 0.36, 0.24, 1)
    love.graphics.rectangle("fill", x + w * 0.02, lane_top - 82, w * 0.20, 84)
    love.graphics.rectangle("fill", x + w * 0.68, lane_top - 94, w * 0.28, 96)
    love.graphics.setColor(0.76, 0.46, 0.30, 1)
    love.graphics.rectangle("fill", x + w * 0.04, lane_top - 82, w * 0.10, 84)
  else
    -- Void Realm
    love.graphics.setColor(0.30, 0.20, 0.44, 0.7)
    love.graphics.circle("fill", x + w * 0.50, lane_top - 30, 56)
    love.graphics.setColor(0.48, 0.30, 0.68, 0.6)
    love.graphics.circle("fill", x + w * 0.50, lane_top - 30, 34)
  end

  love.graphics.setColor(b.ground)
  love.graphics.rectangle("fill", x, lane_top, w, y + h - lane_top)
  if biome_id == "ancient_forest" then
    -- Dirt road strip + mini blue keep fortress (Shots #1 & #6!)
    love.graphics.setColor(0.77, 0.68, 0.49, 1)
    love.graphics.rectangle("fill", x, lane_top + (lane_bot - lane_top) * 0.34, w, (lane_bot - lane_top) * 0.34)
    love.graphics.setColor(0.83, 0.85, 0.87, 1)
    love.graphics.rectangle("fill", x + 3, lane_top + (lane_bot - lane_top) * 0.25, 18, 28)
    love.graphics.setColor(0.23, 0.51, 0.96, 1)
    love.graphics.rectangle("fill", x + 4, lane_top + (lane_bot - lane_top) * 0.25 - 8, 6, 9)
    love.graphics.rectangle("fill", x + 14, lane_top + (lane_bot - lane_top) * 0.25 - 8, 6, 9)
    -- Stone retaining wall + turquoise water shoreline
    love.graphics.setColor(0.33, 0.38, 0.42, 1)
    love.graphics.rectangle("fill", x, lane_bot, w, 8)
    love.graphics.setColor(0.31, 0.66, 0.66, 1)
    love.graphics.rectangle("fill", x, lane_bot + 8, w, y + h - (lane_bot + 8))
  else
    love.graphics.setColor(b.trim)
    love.graphics.rectangle("fill", x, lane_bot, w, y + h - lane_bot)
  end
end

-- Per-arena playable floor planes matched to each arena JPEG so ALL characters stand on solid ground!
local BIOME_LANES = {
  ancient_forest    = { top = 0.46, bot = 0.88 },
  ashen_sanctum     = { top = 0.46, bot = 0.88 },
  void_realm        = { top = 0.34, bot = 0.86 },
  deep_cavern       = { top = 0.34, bot = 0.86 },
  volcanic_lands    = { top = 0.44, bot = 0.88 },
  redrock_canyon    = { top = 0.44, bot = 0.88 },
  frozen_kingdom    = { top = 0.30, bot = 0.84 },
  frostveil_citadel = { top = 0.30, bot = 0.84 },
  sky_citadel       = { top = 0.62, bot = 0.90 },
  sunken_sanctum    = { top = 0.63, bot = 0.90 },
  obsidian_caldera  = { top = 0.61, bot = 0.83 },
  starlight_nexus   = { top = 0.56, bot = 0.85 },
}

local function get_lanes(biome_id, y, h)
  local cfg = BIOME_LANES[biome_id or "ancient_forest"] or BIOME_LANES.ancient_forest
  return y + h * cfg.top, y + h * cfg.bot
end

function M.cell_center(x, y, w, h, col, row, biome_id)
  local lane_top, lane_bot = get_lanes(biome_id, y, h)
  local wall_w = 24
  local grid_w = w - wall_w - 20
  local grid_h = lane_bot - lane_top
  local cell_w = grid_w / 5
  local cell_h = grid_h / 3
  return x + wall_w + (col + 0.5) * cell_w, lane_top + (row + 0.5) * cell_h
end

function M.draw(bv, ui, x, y, w, h, opts)
  local sx = bv.shake > 0 and (math.random() - 0.5) * bv.shake or 0
  local sy = bv.shake > 0 and (math.random() - 0.5) * bv.shake or 0
  local biome_id = opts.biomeId or "ancient_forest"
  local lane_top, lane_bot = get_lanes(biome_id, y, h)
  local wall_w = 24
  local grid_w = w - wall_w - 20
  local grid_h = lane_bot - lane_top
  local cell_w = grid_w / 5
  local cell_h = grid_h / 3

  local function cell_center(col, row)
    return x + wall_w + (col + 0.5) * cell_w, lane_top + (row + 0.5) * cell_h
  end

  local function set_scissor_world(rx, ry, rw, rh)
    if not love.graphics.setScissor then return end
    if love.graphics.transformPoint then
      local x1, y1 = love.graphics.transformPoint(rx, ry)
      local x2, y2 = love.graphics.transformPoint(rx + rw, ry + rh)
      love.graphics.setScissor(
        math.floor(math.min(x1, x2)),
        math.floor(math.min(y1, y2)),
        math.max(1, math.ceil(math.abs(x2 - x1))),
        math.max(1, math.ceil(math.abs(y2 - y1)))
      )
    else
      love.graphics.setScissor(rx, ry, rw, rh)
    end
  end

  love.graphics.push()
  love.graphics.translate(math.floor(sx), math.floor(sy))
  set_scissor_world(x, y, w, h)

  draw_biome(opts.biomeId or "ancient_forest", x, y, w, h, lane_top, lane_bot, bv.time)
  set_scissor_world(x, y, w, h)

  -- Vertical golden summon beam
  if bv.beamTimer > 0 then
    love.graphics.setColor(bv.beamCol[1], bv.beamCol[2], bv.beamCol[3], math.min(0.75, bv.beamTimer))
    local bw = 24 + (1 - bv.beamTimer / 0.85) * 40
    love.graphics.rectangle("fill", bv.beamX - bw / 2, y, bw, h)
  end

  -- Active burning ground tiles (subtle edge glow so characters remain crystal clear)
  if opts.combatSim then
    for _, bt in ipairs(opts.combatSim.burningTiles or {}) do
      local pulse = 0.08 + 0.04 * math.abs(math.sin(bv.time * 6 + bt.row))
      local ry = lane_top + bt.row * cell_h
      love.graphics.setColor(0.96, 0.36, 0.14, pulse)
      love.graphics.rectangle("fill", x + wall_w, ry + cell_h - 10, grid_w, 10)
      love.graphics.setColor(1.0, 0.72, 0.24, pulse * 2.2)
      for fx = 24, grid_w - 24, 68 do
        local fy = ry + cell_h - 5 - math.abs(math.sin(bv.time * 5 + fx)) * 3
        love.graphics.rectangle("fill", x + wall_w + fx, fy, 3, 3)
      end
    end
  end

  -- Deploy hitboxes & selected highlight (open meadow — zero cluttered idle boxes!)
  if opts.mode == "prep" then
    for r = 0, 2 do
      for c = 0, 4 do
        local cx, cy = x + wall_w + c * cell_w, lane_top + r * cell_h
        if opts.absorbMode or (opts.selectedUnit and opts.selectedUnit.row == r and opts.selectedUnit.col == c) then
          if c <= 2 then
            local is_sel = opts.selectedUnit and opts.selectedUnit.row == r and opts.selectedUnit.col == c
            love.graphics.setColor(is_sel and { 0.96, 0.82, 0.34, 0.24 } or { 0.86, 0.28, 0.28, 0.12 })
            love.graphics.rectangle("fill", cx + 4, cy + 4, cell_w - 8, cell_h - 8)
            love.graphics.setColor(is_sel and P.gold or P.crimson)
            love.graphics.rectangle("line", cx + 4, cy + 4, cell_w - 8, cell_h - 8)
          end
        end
        local rr, cc = r, c
        ui.hits[#ui.hits + 1] = { id = "bcell_" .. r .. "_" .. c, x = cx, y = cy, w = cell_w, h = cell_h, fn = function() if opts.onCell then opts.onCell(rr, cc) end end }
      end
    end

    -- Bond tether lines
    for _, b in ipairs(units_mod.compute_active_bonds(opts.units or {})) do
      local ax, ay = cell_center(b.a.col, b.a.row)
      local bx, by = cell_center(b.b.col, b.b.row)
      love.graphics.setColor(b.bond.color[1], b.bond.color[2], b.bond.color[3], 0.7)
      love.graphics.setLineWidth(3)
      love.graphics.line(ax, ay, bx, by)
    end
  end

  local function draw_entity(id, cx, cy, scale, flip_x, flash, hp_pct, en_pct, is_enemy, is_boss, outline, shield, evo_ready, locked, uid, custom_col, custom_crest)
    local img = sprites.get(id, { flipX = flip_x, flash = flash, outline = outline })
    local hd_sp = (not flash) and hd.get_sprite(id) or nil
    local dw, dh = img:getWidth() * scale, img:getHeight() * scale
    local bob = math.sin(bv.time * 4.5 + cx * 0.05) * 1.6
    local em = get_emote_for(bv, uid)
    local edx, edy, erot, esx, esy = get_emote_pose(em)

    -- Clamp X inside playable floor margins so characters never clip off edges/ledges
    cx = math.max(x + wall_w + 18, math.min(x + w - 22, cx))

    -- Single exact ground-contact anchor (feet ALWAYS touch the shadow & aura ring on EVERY arena!)
    local foot_y = math.min(lane_bot + 1, cy + math.min(cell_h * 0.42, is_boss and 22 or 16))
    -- Adaptive height cap so characters fit crisply without piling over rows on narrow bridge arenas
    local max_hd_h = is_boss and math.max(58, math.min(92, cell_h * 2.55)) or math.max(42, math.min(68, cell_h * 1.85))
    local target_sz = is_boss and math.min(scale * 25, max_hd_h) or math.min(scale * 21, max_hd_h)
    local hw, hh, s_fit
    if hd_sp then
      s_fit = target_sz / math.max(hd_sp.w, hd_sp.h)
      hw, hh = hd_sp.w * s_fit, hd_sp.h * s_fit
    else
      hw, hh = dw, dh
    end
    local vis_top_y = foot_y - hh
    local vis_half_w = hw * 0.5
    local ring_rx = math.max(12, math.min(is_boss and 36 or 24, hw * (is_boss and 0.48 or 0.44)))
    local ring_ry = is_boss and 7 or 4.5

    -- Glowing threat aura ring (enemies/bosses) or custom aura ring (allies) firmly under boots
    if is_enemy or is_boss then
      love.graphics.setColor(is_boss and 1.0 or 0.96, is_boss and 0.28 or 0.30, is_boss and 0.28 or 0.38, is_boss and 0.92 or 0.72)
      love.graphics.setLineWidth(is_boss and 2.8 or 1.8)
      love.graphics.ellipse("line", cx + edx, foot_y, ring_rx, ring_ry)
    else
      local acol = custom_col or (evo_ready and P.gold or P.sky)
      love.graphics.setColor(acol[1], acol[2], acol[3], 0.72)
      love.graphics.setLineWidth(1.8)
      love.graphics.ellipse("line", cx + edx, foot_y, ring_rx, ring_ry)
    end
    -- Rotating golden rune circle behind charged Arcanist/Pyromancer
    if not is_enemy and (id == "arcanist" or id == "pyromancer") and (not en_pct or en_pct >= 0.5) then
      love.graphics.setBlendMode("add")
      love.graphics.setColor(1.0, 0.88, 0.32, 0.52)
      love.graphics.setLineWidth(1.5)
      love.graphics.circle("line", cx + edx + 8, foot_y - hh * 0.55 + bob, 13)
      love.graphics.setBlendMode("alpha")
    end
    -- Solid contact shadow directly under boots
    love.graphics.setColor(0.08, 0.06, 0.09, 0.48)
    love.graphics.ellipse("fill", cx + edx, foot_y, ring_rx * 0.88, is_boss and 6 or 3.8)
    love.graphics.push()
    love.graphics.translate(cx + edx, foot_y + edy + bob)
    if erot ~= 0 then love.graphics.rotate(erot) end
    love.graphics.scale(esx, esy)
    if is_enemy then
      local t = hd.get_enemy_tint(id)
      love.graphics.setColor(t[1], t[2], t[3], 1)
    else
      love.graphics.setColor(1, 1, 1, 1)
    end
    if hd_sp then
      -- Native left-facing villain sprites stay facing LEFT toward heroes; right-facing sprites respect flip_x
      local fx = (flip_x and not hd.is_left_facing(id)) and -1 or 1
      love.graphics.draw(hd_sp.img, hd_sp.quad, fx * (-hw / 2), -hh + 2, 0, fx * s_fit, s_fit)
    else
      love.graphics.draw(img, -dw / 2, -dh + 2, 0, scale, scale)
    end
    love.graphics.pop()
    if custom_crest and not is_enemy then
      love.graphics.setColor(custom_col or P.gold)
      love.graphics.print(custom_crest, cx + vis_half_w * 0.8, math.max(y + 18, vis_top_y - 16 + bob))
    end
    -- Per-emote custom animated world FX around hero!
    if em then
      local et = math.max(0, em.maxLife - em.life)
      if em.id == "emote_crown" then
        love.graphics.setBlendMode("add")
        love.graphics.setColor(1.0, 0.88, 0.32, 0.28)
        love.graphics.rectangle("fill", cx - 18, foot_y - hh - 20, 36, hh + 24)
        love.graphics.setBlendMode("alpha")
        love.graphics.setColor(1.0, 0.86, 0.20)
        love.graphics.polygon("fill", cx - 10, vis_top_y - 2, cx - 12, vis_top_y - 12, cx - 5, vis_top_y - 6, cx, vis_top_y - 16, cx + 5, vis_top_y - 6, cx + 12, vis_top_y - 12, cx + 10, vis_top_y - 2)
      elseif em.id == "emote_hold" then
        love.graphics.setBlendMode("add")
        love.graphics.setColor(0.22, 0.74, 0.97, 0.35)
        love.graphics.circle("fill", cx, foot_y - hh * 0.5, 26 + math.sin(et * 12) * 3)
        love.graphics.setColor(0.49, 0.83, 0.99, 0.9)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", cx, foot_y - hh * 0.5, 26 + math.sin(et * 12) * 3)
        love.graphics.setBlendMode("alpha")
      elseif em.id == "emote_boom" then
        love.graphics.setBlendMode("add")
        love.graphics.setColor(1.0, 0.42, 0.12, math.max(0, 1 - et))
        love.graphics.circle("fill", cx, foot_y - hh * 0.5, 20 + et * 26)
        love.graphics.setColor(1.0, 0.92, 0.30, math.max(0, 1 - et))
        love.graphics.circle("fill", cx, foot_y - hh * 0.5, 11 + et * 13)
        love.graphics.setBlendMode("alpha")
      elseif em.id == "emote_cold" then
        love.graphics.setColor(0.49, 0.83, 0.99, 0.85)
        love.graphics.ellipse("line", cx, foot_y, 26, 7)
      elseif em.id == "emote_laugh" then
        love.graphics.setColor(0.98, 0.57, 0.24, 0.95)
        love.graphics.print("HA!", cx + 18, vis_top_y - (et * 28) % 24)
        love.graphics.print("HA!", cx - 32, vis_top_y + 8 - ((et + 0.4) * 28) % 24)
      elseif em.id == "emote_charge" then
        love.graphics.setColor(0.94, 0.27, 0.27, 0.9)
        love.graphics.setLineWidth(2)
        love.graphics.line(cx - 32, foot_y - hh * 0.55, cx - 14, foot_y - hh * 0.55)
        love.graphics.line(cx - 36, foot_y - hh * 0.35, cx - 16, foot_y - hh * 0.35)
      end
    end

    if shield and shield > 0 then
      love.graphics.setColor(P.sky)
      love.graphics.setLineWidth(2)
      love.graphics.rectangle("line", cx - hw * 0.5, foot_y - hh + bob, hw, hh)
    end

    if not is_boss then
      local bw, bh = 36, 5
      local bx = cx - bw / 2
      local by = math.max(y + 18, vis_top_y - 10 + bob)
      love.graphics.setColor(P.plumDark); love.graphics.rectangle("fill", bx - 1, by - 1, bw + 2, bh + (en_pct and 5 or 2))
      love.graphics.setColor(0.18, 0.12, 0.16); love.graphics.rectangle("fill", bx, by, bw, bh)
      love.graphics.setColor(is_enemy and P.crimson or P.jade); love.graphics.rectangle("fill", bx, by, bw * math.max(0, hp_pct), bh)
      if en_pct then
        love.graphics.setColor(0.09, 0.14, 0.22); love.graphics.rectangle("fill", bx, by + bh + 1, bw, 2)
        love.graphics.setColor(P.sky); love.graphics.rectangle("fill", bx, by + bh + 1, bw * math.min(1, en_pct), 2)
      end
    end
    if evo_ready then
      local ex = cx - 30
      local ey = math.max(y + 16, vis_top_y - 16 + bob)
      love.graphics.setColor(P.gold); love.graphics.rectangle("fill", ex, ey, 11, 11)
      love.graphics.setColor(P.ink); love.graphics.print("^", ex + 2, ey - 1)
    end
    if locked then
      love.graphics.setColor(P.sky); love.graphics.print("L", cx + 22, math.max(y + 16, vis_top_y - 16 + bob))
    end
  end

  if opts.mode == "prep" or opts.mode == "title" then
    local prep_list = {}
    local ally_used = {}
    for _, u in ipairs(opts.units or {}) do
      local acol, arow = u.col or 1, u.row or 1
      local akey = tostring(math.floor(acol + 0.5)) .. ":" .. tostring(math.floor(arow + 0.5))
      if ally_used[akey] then
        for _, cc in ipairs({ 2, 1, 0 }) do
          local found = false
          for _, rr in ipairs({ 1, 0, 2 }) do
            local nk = cc .. ":" .. rr
            if not ally_used[nk] then acol, arow = cc, rr; akey = nk; found = true; break end
          end
          if found then break end
        end
      end
      ally_used[akey] = true
      local cx, cy = cell_center(acol, arow)
      local eff = opts.computeStats and opts.computeStats(u) or { maxHp = 200 }
      local rim = (u.readyToEvolve and not u.evolutionId) and P.gold
        or (opts.selectedUnit and opts.selectedUnit.uid == u.uid) and P.goldLight
        or u.advanced and P.sky or { 1, 0.98, 0.94 }
      prep_list[#prep_list + 1] = {
        sortY = cy, id = u.evolutionId or u.baseId, cx = cx, cy = cy, sc = 2.9,
        flip = false, hp = (u.currentHp or eff.maxHp) / eff.maxHp, isEnemy = false, isBoss = false,
        rim = rim, evo = u.readyToEvolve and not u.evolutionId, locked = u.locked,
        uid = u.uid, ccol = u.customPrimary, ccrest = u.customCrest,
      }
    end
    if opts.waveDef then
      local col_used = {}
      for _, sp in ipairs(opts.waveDef.spawns or {}) do
        local ecol = sp.col
        local ck = tostring(math.floor(ecol + 0.5))
        -- Smart prep stagger so enemies in the same column fan out clearly instead of stacking!
        if col_used[ck] then
          local off = (sp.row == 0 and -0.42) or (sp.row == 2 and -0.34) or 0.24
          ecol = math.max(2.9, math.min(4.45, ecol + off))
        end
        col_used[ck] = true
        local cx, cy = cell_center(ecol, sp.row)
        prep_list[#prep_list + 1] = {
          sortY = cy, id = sp.id, cx = cx, cy = cy, sc = sp.isBoss and 3.6 or 2.75,
          flip = true, hp = 1, isEnemy = true, isBoss = sp.isBoss,
        }
      end
    end
    table.sort(prep_list, function(a, b) return a.sortY < b.sortY end)
    for _, p in ipairs(prep_list) do
      draw_entity(p.id, p.cx, p.cy, p.sc, p.flip, false, p.hp, nil, p.isEnemy, p.isBoss, p.rim, 0, p.evo, p.locked, p.uid, p.ccol, p.ccrest)
    end
  elseif opts.mode == "combat" and opts.combatSim then
    local sim = opts.combatSim
    local boss = nil
    for _, e in ipairs(sim.enemies) do
      if e.isBoss and e.alive then boss = e; break end
    end
    if boss then
      local bw = w * 0.62
      local bx, by = x + (w - bw) / 2, y + 40
      love.graphics.setColor(P.plumDark); love.graphics.printf(boss.name, x, by - 14, w, "center")
      love.graphics.rectangle("fill", bx - 2, by - 2, bw + 4, 13)
      love.graphics.setColor(P.crimson); love.graphics.rectangle("fill", bx, by, bw * math.max(0, boss.hp / boss.maxHp), 9)
    end

    for _, e in ipairs(sim.enemies) do
      if e.isBoss and e.alive and e.telegraphActive then
        for _, r in ipairs(e.telegraphRows) do
          love.graphics.setColor(0.85, 0.25, 0.25, 0.30 + 0.14 * math.abs(math.sin(bv.time * 10)))
          love.graphics.rectangle("fill", x + wall_w, lane_top + r * cell_h, grid_w, cell_h)
          love.graphics.setColor(1, 0.95, 0.88)
          love.graphics.printf("SLAM " .. string.format("%.1fs", e.telegraphTimer), x + wall_w, lane_top + r * cell_h + cell_h * 0.4, grid_w, "center")
        end
      end
    end

    local draw_list = {}
    for _, a in ipairs(sim.allies) do if a.alive then draw_list[#draw_list + 1] = a end end
    for _, e in ipairs(sim.enemies) do if e.alive then draw_list[#draw_list + 1] = e end end
    table.sort(draw_list, function(a, b) return a.y < b.y end)

    for _, u in ipairs(draw_list) do
      local cx, cy = cell_center(u.x, u.y)
      local is_ally = u.team == "ally"
      local id = is_ally and (u.evolutionId or u.baseId) or u.enemyId
      local rim = is_ally and { 1, 0.98, 0.94 } or (sim.order == "focus" and sim.focusEnemyUid == u.uid and P.crimson or nil)
      local sw_t = math.max(0, (u.swingTimer or 0) / 0.30)
      local pa_t = math.max(0, (u.parryTimer or 0) / 0.30)
      local is_duel_sw = (sw_t > 0 or pa_t > 0)
      local lunge_x = is_duel_sw and (math.sin(math.max(sw_t, pa_t) * math.pi) * (is_ally and 21 or -21)) or 0
      draw_entity(id, cx + lunge_x, cy, u.isBoss and 3.8 or 2.9, not is_ally, u.flashTimer > 0, u.hp / u.maxHp, is_ally and (u.energy / u.energyMax) or nil, not is_ally, u.isBoss, rim, u.shield, false, false, u.uid, u.customPrimary, u.customCrest)
      -- Animated gleaming Broadsword meeting opponent blade-to-blade!
      if (u.range or 1) <= 1.8 then
        local dir = is_ally and 1 or -1
        local sw_col = is_ally and (sim.swordColor or { 0.96, 0.81, 0.37 }) or { 0.98, 0.44, 0.52 }
        local ang = pa_t > 0 and (dir * (0.48 + math.sin(pa_t * math.pi) * 0.42))
          or (sw_t > 0 and (dir * (-0.75 + math.sin((1 - sw_t) * math.pi) * 1.68)) or (dir * 0.28))
        local hand_y = math.min(lane_bot, cy + math.min(cell_h * 0.42, u.isBoss and 22 or 16)) - (u.isBoss and 34 or 22)
        love.graphics.push()
        love.graphics.translate(cx + lunge_x + dir * 13, hand_y)
        love.graphics.rotate(ang)
        -- Hilt & crossguard
        love.graphics.setColor(0.36, 0.24, 0.14, 1)
        love.graphics.rectangle("fill", -2.5, 0, 5, 9)
        love.graphics.setColor(0.95, 0.78, 0.28, 1)
        love.graphics.rectangle("fill", -9, -2.5, 18, 3.5)
        -- Glowing steel broadsword blade
        love.graphics.setColor(sw_col[1], sw_col[2], sw_col[3], 1)
        love.graphics.polygon("fill", -3.6, -2, -2.6, -33, 0, -42, 2.6, -33, 3.6, -2)
        love.graphics.setColor(0.08, 0.05, 0.04, 0.65)
        love.graphics.setLineWidth(1.1)
        love.graphics.polygon("line", -3.6, -2, -2.6, -33, 0, -42, 2.6, -33, 3.6, -2)
        love.graphics.setColor(1, 1, 1, is_duel_sw and 0.98 or 0.60)
        love.graphics.rectangle("fill", -0.9, -35, 1.8, 32)
        love.graphics.pop()
      end
      if not is_ally then
        local eu = u.uid
        ui.hits[#ui.hits + 1] = { id = "foe_" .. eu, x = cx - 22, y = cy - 28, w = 44, h = 48, fn = function() if opts.onFocus then opts.onFocus(eu) end end }
      end
    end

    for _, p in ipairs(sim.projectiles or {}) do
      local dur = p.maxLife or 0.28
      local t = math.max(0, math.min(1, 1 - (p.life / dur)))
      local fx, fy = cell_center(p.fromX, p.fromY)
      local tx, ty = cell_center(p.toX, p.toY)
      -- Launch from caster's hands/chest and impact opponent's chest/body (NOT their legs!)
      fy = fy + body_offset_y(p.fromBoss)
      ty = ty + body_offset_y(p.toBoss)
      local kind = p.kind or "fire"
      local arc = (kind == "arrow") and 16 or 10
      local function pos_at(u)
        return fx + (tx - fx) * u, fy + (ty - fy) * u - math.sin(u * math.pi) * arc
      end
      local px, py = pos_at(t)
      local ppx, ppy = pos_at(math.max(0, t - 0.08))
      local ang = math.atan2(py - ppy, px - ppx)

      if kind == "arrow" then
        local tailx, taily = pos_at(math.max(0, t - 0.22))
        love.graphics.setColor(1.0, 0.96, 0.72, 0.34)
        love.graphics.setLineWidth(2)
        love.graphics.line(tailx, taily, px, py)
        love.graphics.push()
        love.graphics.translate(px, py)
        love.graphics.rotate(ang)
        love.graphics.setColor(0.24, 0.14, 0.09, 1)
        love.graphics.rectangle("fill", -13, -1, 14, 2)
        love.graphics.setColor(0.49, 0.83, 0.99, 1)
        love.graphics.polygon("fill", 0, -3.2, 6, 0, 0, 3.2)
        love.graphics.setColor(0.96, 0.93, 0.86, 1)
        love.graphics.rectangle("fill", -14, -3, 3, 2)
        love.graphics.rectangle("fill", -14, 1, 3, 2)
        love.graphics.pop()
      else
        local is_fire = (kind == "fire")
        local out_c = (kind == "aether") and { 0.22, 0.74, 0.97 } or (kind == "hex" and { 0.66, 0.33, 0.97 } or { 0.86, 0.16, 0.12 })
        local mid_c = (kind == "aether") and { 0.73, 0.90, 0.99 } or (kind == "hex" and { 0.91, 0.47, 0.98 } or { 0.98, 0.46, 0.08 })
        local hot_c = (kind == "aether") and { 0.88, 0.95, 1.00 } or (kind == "hex" and { 0.98, 0.91, 1.00 } or { 1.00, 0.88, 0.28 })

        love.graphics.setBlendMode("add")
        -- Compact 3-dot ember trail so units stay fully readable
        for s = 3, 1, -1 do
          local sx, sy = pos_at(math.max(0, t - s * 0.045))
          local c = (s == 3) and out_c or ((s == 2) and mid_c or hot_c)
          love.graphics.setColor(c[1], c[2], c[3], (1 - s / 4) * (is_fire and 0.45 or 0.58))
          love.graphics.circle("fill", sx, sy, math.max(1.2, (is_fire and 3.4 or 3.8) - s * 0.7))
        end

        -- Crisp small bolt aimed squarely at opponent's torso
        love.graphics.push()
        love.graphics.translate(px, py)
        love.graphics.rotate(ang)
        love.graphics.setColor(out_c[1], out_c[2], out_c[3], is_fire and 0.24 or 0.32)
        love.graphics.circle("fill", 0, 0, is_fire and 6.2 or 6.0)
        love.graphics.setColor(mid_c[1], mid_c[2], mid_c[3], is_fire and 0.72 or 0.82)
        love.graphics.polygon("fill", 5, 0, 1, -3.2, -8, 0, 1, 3.2)
        love.graphics.setColor(hot_c[1], hot_c[2], hot_c[3], 0.9)
        love.graphics.ellipse("fill", 0.5, 0, 3.0, 1.8)
        love.graphics.pop()
        love.graphics.setBlendMode("alpha")
      end
    end
  end

  for _, g in ipairs(bv.gems) do
    love.graphics.setColor(0.08, 0.06, 0.08, 1)
    love.graphics.polygon("fill", g.x, g.y - 6, g.x + 5, g.y, g.x, g.y + 6, g.x - 5, g.y)
    love.graphics.setColor(g.color)
    love.graphics.polygon("fill", g.x, g.y - 4, g.x + 3.5, g.y, g.x, g.y + 4, g.x - 3.5, g.y)
  end
  for _, f in ipairs(bv.fires) do
    local a = math.min(1, f.life / math.max(0.25, f.maxLife * 0.4))
    draw_fire(bv.time, f.x, f.y + 8, 7 * math.max(0.45, a), f.seed, a)
  end
  -- Glowing melee Sword Slash crescent arcs!
  for _, sl in ipairs(bv.slashes or {}) do
    local p = 1 - math.max(0, sl.life / sl.maxLife)
    local a = math.max(0, sl.life / sl.maxLife)
    local sc = sl.color or P.goldLight
    love.graphics.push()
    love.graphics.translate(sl.x, sl.y - 6)
    love.graphics.scale(sl.dir or 1, 1)
    love.graphics.setBlendMode("add")
    local r = 20 + p * 18
    love.graphics.setColor(sc[1], sc[2], sc[3], a * 0.92)
    love.graphics.setLineWidth(7 * a + 1.5)
    love.graphics.arc("line", "open", -6, 0, r, -1.25 + p * 0.5, 0.85 + p * 0.55)
    love.graphics.setColor(1, 1, 1, a)
    love.graphics.setLineWidth(2.5 * a + 0.5)
    love.graphics.arc("line", "open", -6, 0, r, -1.1 + p * 0.5, 0.72 + p * 0.55)
    love.graphics.setBlendMode("alpha")
    love.graphics.pop()
  end
  -- Crossed Blade-Clash X-Star Flare & Metallic Shock Ring!
  for _, cl in ipairs(bv.clashes or {}) do
    local p = 1 - math.max(0, cl.life / cl.maxLife)
    local a = math.max(0, cl.life / cl.maxLife)
    love.graphics.setBlendMode("add")
    love.graphics.setColor(1.0, 0.88, 0.42, a * 0.85)
    love.graphics.setLineWidth(2.5 * a + 0.8)
    love.graphics.circle("line", cl.x, cl.y - 8, 8 + p * 26)
    local arm = 14 + p * 16
    love.graphics.setColor(1.0, 0.98, 0.84, a)
    love.graphics.setLineWidth(3.2 * a + 0.8)
    love.graphics.line(cl.x - arm, cl.y - 8 - arm * 0.75, cl.x + arm, cl.y - 8 + arm * 0.75)
    love.graphics.line(cl.x - arm, cl.y - 8 + arm * 0.75, cl.x + arm, cl.y - 8 - arm * 0.75)
    love.graphics.setColor(1.0, 1.0, 1.0, a)
    love.graphics.circle("fill", cl.x, cl.y - 8, 7 * a)
    love.graphics.setBlendMode("alpha")
  end
  for _, b in ipairs(bv.fireBlasts) do
    local p = 1 - math.max(0, b.life / b.maxLife)
    local fade = math.max(0, b.life / b.maxLife)
    love.graphics.setBlendMode("add")
    love.graphics.setColor(1.0, 0.58, 0.18, fade * 0.42)
    love.graphics.setLineWidth(math.max(1.0, 2.0 * fade))
    love.graphics.ellipse("line", b.x, b.y, b.radius * (0.4 + p * 0.85), b.radius * (0.28 + p * 0.52))
    love.graphics.setColor(1.0, 0.86, 0.42, fade * 0.34)
    love.graphics.circle("fill", b.x, b.y, b.radius * 0.32 * fade)
    love.graphics.setBlendMode("alpha")
  end
  for _, ls in ipairs(bv.lasers) do
    local a = math.max(0, ls.life / ls.maxLife)
    love.graphics.setColor(ls.color[1], ls.color[2], ls.color[3], a)
    love.graphics.setLineWidth(6); love.graphics.line(ls.x1, ls.y1, ls.x2, ls.y2)
    love.graphics.setColor(1, 0.96, 0.88, a)
    love.graphics.setLineWidth(2); love.graphics.line(ls.x1, ls.y1, ls.x2, ls.y2)
  end
  for _, pl in ipairs(bv.pillars) do
    local a = math.max(0, pl.life / pl.maxLife)
    local pw = 8 + (1 - a) * 10
    love.graphics.setBlendMode("add")
    love.graphics.setColor(pl.color[1], pl.color[2], pl.color[3], a * 0.36)
    love.graphics.rectangle("fill", pl.x - pw / 2, y, pw, pl.y - y + 10)
    love.graphics.setColor(1, 0.96, 0.82, a * 0.42)
    love.graphics.rectangle("fill", pl.x - pw * 0.2, y, pw * 0.4, pl.y - y + 10)
    love.graphics.setBlendMode("alpha")
    draw_fire(bv.time, pl.x, pl.y + 8, 6 * a, pl.x * 0.1, a)
  end
  for _, lt in ipairs(bv.lightnings) do
    local a = math.max(0, lt.life / lt.maxLife)
    love.graphics.setColor(lt.color[1], lt.color[2], lt.color[3], a)
    love.graphics.setLineWidth(5)
    love.graphics.line(lt.pts)
    love.graphics.setColor(1, 1, 1, a)
    love.graphics.setLineWidth(2)
    love.graphics.line(lt.pts)
  end
  for _, p in ipairs(bv.particles) do
    love.graphics.setColor(p.color[1], p.color[2], p.color[3], math.min(1, p.life * 2))
    love.graphics.rectangle("fill", p.x, p.y, 4, 4)
  end
  for _, pop in ipairs(bv.popups) do
    love.graphics.setColor(0.12, 0.09, 0.12, math.min(1, pop.life * 2))
    love.graphics.printf(pop.text, pop.x - 49, pop.y + 1, 100, "center")
    love.graphics.setColor(pop.color[1], pop.color[2], pop.color[3], math.min(1, pop.life * 2))
    love.graphics.printf(pop.text, pop.x - 50, pop.y, 100, "center")
  end
local function draw_emote_glyph(glyph, cx, cy, col, elapsed)
  love.graphics.push()
  love.graphics.translate(cx, cy)
  if glyph == "star" or glyph == "ice" or glyph == "spark" then
    love.graphics.rotate(elapsed * 2.4)
  elseif glyph == "grin" or glyph == "skull" then
    love.graphics.rotate(math.sin(elapsed * 12) * 0.2)
  elseif glyph == "sword" then
    love.graphics.rotate(-0.3 + math.sin(elapsed * 14) * 0.25)
  end
  love.graphics.setColor(col[1], col[2], col[3], 1)
  love.graphics.setLineWidth(1.6)
  if glyph == "star" then
    love.graphics.polygon("fill", 0,-6, 2,-2, 6,-1.5, 3,1.5, 4,5.5, 0,3.5, -4,5.5, -3,1.5, -6,-1.5, -2,-2)
  elseif glyph == "sword" then
    love.graphics.line(-5, 5, 5, -5)
    love.graphics.line(-4, 1, -1, 4)
  elseif glyph == "shield" then
    love.graphics.polygon("fill", 0,-6, 5,-3.5, 4.5,1.5, 0,6, -4.5,1.5, -5,-3.5)
  elseif glyph == "spark" then
    love.graphics.polygon("fill", 0,-6, 1.8,-1.8, 6,0, 1.8,1.8, 0,6, -1.8,1.8, -6,0, -1.8,-1.8)
  elseif glyph == "crown" then
    love.graphics.polygon("fill", -5,4, -6,-3, -2.5,0, 0,-5, 2.5,0, 6,-3, 5,4)
  elseif glyph == "grin" then
    love.graphics.circle("fill", 0, 0, 5.5)
    love.graphics.setColor(0.08, 0.06, 0.08, 1)
    love.graphics.circle("fill", -2, -1.5, 1); love.graphics.circle("fill", 2, -1.5, 1)
    love.graphics.line(-2.5, 2, 0, 3.2, 2.5, 2)
  elseif glyph == "burst" then
    love.graphics.polygon("fill", 0,-6.5, 2,-2.2, 6.2,-2.8, 2.8,0.8, 5.5,5, 0,2.6, -5.5,5, -2.8,0.8, -6.2,-2.8, -2,-2.2)
  elseif glyph == "gem" then
    love.graphics.polygon("fill", 0,-6, 5,-1, 0,6, -5,-1)
  elseif glyph == "ice" then
    love.graphics.line(0,-6, 0,6); love.graphics.line(-6,0, 6,0); love.graphics.line(-4,-4, 4,4); love.graphics.line(4,-4, -4,4)
  elseif glyph == "skull" then
    love.graphics.circle("fill", 0, -1, 4.5)
    love.graphics.rectangle("fill", -2.8, 2, 5.6, 3.2)
    love.graphics.setColor(0.08, 0.06, 0.08, 1)
    love.graphics.circle("fill", -1.6, -1, 1.2); love.graphics.circle("fill", 1.6, -1, 1.2)
  end
  love.graphics.pop()
end

  if love.graphics.setScissor then love.graphics.setScissor() end
  love.graphics.pop()

  -- Draw Emote speech bubbles & arena-top announcement OUTSIDE setScissor so HiDPI Android scaling NEVER clips them!
  if #bv.emotes > 0 then
    local latest = bv.emotes[#bv.emotes]
    local l_alpha = latest.life < 0.35 and math.max(0, latest.life / 0.35) or 1
    local top_w, top_h = math.max(118, #latest.label * 9 + 46), 28
    local top_x = x + w / 2 - top_w / 2
    local top_y = y + 40
    love.graphics.setColor(0.06, 0.08, 0.14, 0.94 * l_alpha)
    love.graphics.rectangle("fill", top_x - 2, top_y - 2, top_w + 4, top_h + 4, 14, 14)
    love.graphics.setColor(latest.border[1], latest.border[2], latest.border[3], l_alpha)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", top_x, top_y, top_w, top_h, 12, 12)
    draw_emote_glyph(latest.glyph or "star", top_x + 18, top_y + top_h / 2, latest.accent, math.max(0, latest.maxLife - latest.life))
    love.graphics.setColor(latest.bg[1], latest.bg[2], latest.bg[3], l_alpha)
    love.graphics.printf(latest.label, top_x + 28, top_y + 7, top_w - 34, "center")
  end

  for _, em in ipairs(bv.emotes) do
    local ex, ey = em.col or 1.5, em.row or 1.0
    if em.ownerUid and opts.combatSim then
      local found = false
      for _, a in ipairs(opts.combatSim.allies or {}) do
        if a.uid == em.ownerUid and a.alive then ex, ey = a.x or ex, a.y or ey; found = true; break end
      end
      if not found then
        for _, e in ipairs(opts.combatSim.enemies or {}) do
          if e.uid == em.ownerUid and e.alive then ex, ey = e.x or ex, e.y or ey; found = true; break end
        end
      end
      if found then em.col, em.row = ex, ey end
    elseif em.ownerUid and opts.units then
      for _, u in ipairs(opts.units) do
        if u.uid == em.ownerUid then ex, ey = u.col or ex, u.row or ey; break end
      end
    end
    local px, py = cell_center(ex, ey)
    local elapsed = math.max(0, em.maxLife - em.life)
    local pop = elapsed < 0.14 and (0.55 + (elapsed / 0.14) * 0.55) or elapsed < 0.24 and (1.10 - ((elapsed - 0.14) / 0.10) * 0.10) or 1.0
    local bw, bh = math.max(78, #em.label * 7.8 + 34), 26
    local bx = math.max(x + bw / 2 + 4, math.min(x + w - bw / 2 - 4, px))
    local by = math.max(y + bh / 2 + 4, math.min(y + h - bh / 2 - 6, py - 56 + math.sin(bv.time * 7 + ex) * 2.5))
    local alpha = em.life < 0.35 and math.max(0, em.life / 0.35) or 1
    love.graphics.push()
    love.graphics.translate(bx, by)
    love.graphics.scale(pop, pop)
    love.graphics.setColor(0.06, 0.05, 0.08, alpha)
    love.graphics.rectangle("fill", -bw / 2 - 2, -bh / 2 - 2, bw + 4, bh + 4)
    love.graphics.setColor(em.border[1], em.border[2], em.border[3], alpha)
    love.graphics.rectangle("fill", -bw / 2 - 1, -bh / 2 - 1, bw + 2, bh + 2)
    love.graphics.setColor(em.bg[1], em.bg[2], em.bg[3], alpha)
    love.graphics.rectangle("fill", -bw / 2 + 1, -bh / 2 + 1, bw - 2, bh - 2)
    love.graphics.setColor(0.06, 0.05, 0.08, alpha)
    love.graphics.polygon("fill", -5, bh / 2, 0, bh / 2 + 7, 5, bh / 2)
    draw_emote_glyph(em.glyph or "star", -bw / 2 + 13, 0, em.accent, elapsed)
    love.graphics.setColor(0.08, 0.06, 0.08, alpha)
    love.graphics.printf(em.label, -bw / 2 + 22, -6, bw - 24, "center")
    love.graphics.pop()
  end
  if love.graphics.setLineWidth then love.graphics.setLineWidth(1) end
end

return M
