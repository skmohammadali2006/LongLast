-- FATEFORGE LÖVE2D — Studio HD Asset Loader (Cover Art, 4 Biome Arenas & Chroma-Keyed Character Sprites) + CoverFx
local M = {}

local bg_cache = {}
local raw_sprite_cache = {}
local cover_img = nil
local initialized = false

local BG_FILES = {
  ancient_forest    = "assets/bg_meadow.jpg",
  ashen_sanctum     = "assets/bg_meadow.jpg",
  frozen_kingdom    = "assets/bg_winter.jpg",
  frostveil_citadel = "assets/bg_winter.jpg",
  volcanic_lands    = "assets/bg_canyon.jpg",
  redrock_canyon    = "assets/bg_canyon.jpg",
  void_realm        = "assets/bg_cavern.jpg",
  deep_cavern       = "assets/bg_cavern.jpg",
}

local SPRITE_FILES = {
  vanguard         = "assets/vanguard.jpg",
  bulwark_paladin  = "assets/vanguard.jpg",
  rift_berserker   = "assets/vanguard.jpg",
  ironclad         = "assets/ironclad.jpg",
  aegis_sentinel   = "assets/ironclad.jpg",
  thorn_bastion    = "assets/ironclad.jpg",
  skirmisher       = "assets/skirmisher.jpg",
  storm_archer     = "assets/skirmisher.jpg",
  venom_stalker    = "assets/skirmisher.jpg",
  arcanist         = "assets/arcanist.jpg",
  pyromancer       = "assets/arcanist.jpg",
  wisp             = "assets/sunweaver.jpg",
  sunweaver        = "assets/sunweaver.jpg",
  astral_guide     = "assets/sunweaver.jpg",
  warg             = "assets/warg.jpg",
  fang_stalker     = "assets/warg.jpg",
  alpha_dire       = "assets/warg.jpg",
  obsidian_guard   = "assets/orc.jpg",
  swarmer          = "assets/orc.jpg",
  shieldbearer     = "assets/orc.jpg",
  ash_crawler      = "assets/orc.jpg",
  archer           = "assets/skirmisher.jpg",
  cinder_bolt      = "assets/skirmisher.jpg",
  disruptor        = "assets/arcanist.jpg",
  null_hexer       = "assets/arcanist.jpg",
  summoner         = "assets/arcanist.jpg",
  rift_caller      = "assets/arcanist.jpg",
  assassin         = "assets/warg.jpg",
  shade_blade      = "assets/warg.jpg",
  healer           = "assets/sunweaver.jpg",
  ember_mender     = "assets/sunweaver.jpg",
  mimic            = "assets/ironclad.jpg",
  shard_mimic      = "assets/ironclad.jpg",
  gatebreaker      = "assets/ironclad.jpg",
  mirror_queen     = "assets/sunweaver.jpg",
  ash_colossus     = "assets/orc.jpg",
  time_warden      = "assets/arcanist.jpg",
  reel_eater       = "assets/warg.jpg",
}

local ENEMY_TINTS = {
  swarmer        = { 1.00, 0.86, 0.86 },
  shieldbearer   = { 0.92, 0.82, 0.88 },
  archer         = { 1.00, 0.68, 0.64 },
  cinder_bolt    = { 1.00, 0.68, 0.64 },
  disruptor      = { 0.82, 0.64, 1.00 },
  null_hexer     = { 0.82, 0.64, 1.00 },
  summoner       = { 0.72, 0.56, 1.00 },
  rift_caller    = { 0.72, 0.56, 1.00 },
  assassin       = { 0.70, 0.58, 0.86 },
  shade_blade    = { 0.70, 0.58, 0.86 },
  healer         = { 1.00, 0.82, 0.60 },
  ember_mender   = { 1.00, 0.82, 0.60 },
  mimic          = { 0.86, 0.68, 0.98 },
  shard_mimic    = { 0.86, 0.68, 0.98 },
  gatebreaker    = { 1.00, 0.54, 0.44 },
  mirror_queen   = { 0.66, 0.94, 1.00 },
  ash_colossus   = { 1.00, 0.58, 0.32 },
  time_warden    = { 0.60, 0.90, 1.00 },
  reel_eater     = { 1.00, 0.42, 0.58 },
}

local logo_fonts = nil
local play_font = nil
local heading_font = nil

function M.get_enemy_tint(id)
  return ENEMY_TINTS[id] or { 1, 0.92, 0.92 }
end

local function load_font_safe(path, size)
  if type(love) ~= "table" or not love.graphics or not love.graphics.newFont then return nil end
  if love.filesystem and love.filesystem.getInfo and love.filesystem.getInfo(path) then
    local ok, f = pcall(love.graphics.newFont, path, size)
    if ok and f then return f end
  end
  local ok2, f2 = pcall(love.graphics.newFont, size)
  return ok2 and f2 or nil
end

local function ensure_fonts()
  if logo_fonts then return end
  logo_fonts = {
    flank  = load_font_safe("assets/fonts/Cinzel-Black.ttf", 58),
    mid    = load_font_safe("assets/fonts/Cinzel-Black.ttf", 46),
    center = load_font_safe("assets/fonts/Cinzel-Black.ttf", 74),
  }
  play_font    = load_font_safe("assets/fonts/Cinzel-Black.ttf", 26)
  heading_font = load_font_safe("assets/fonts/Cinzel-Bold.ttf", 17)
end

function M.get_play_font()
  ensure_fonts()
  return play_font
end

function M.get_heading_font()
  ensure_fonts()
  return heading_font
end

-- Exact SLOTBOUND-style carved serif FateForce wordmark:
--   F (1.24x)  ATE (1.0x)  F (1.56x, tallest!)  ORC (1.0x)  E (1.24x, matches 1st F!)
--   style = "splash" -> Gradient Black with subtle silver rim & glow
--   style = "title"  -> Luminous carved ivory-to-gold with animated pulsing shimmer
function M.draw_fateforce_logo(x, y, w, time, style)
  ensure_fonts()
  local is_splash = (style == "splash" or style == true)
  local prev = love.graphics.getFont and love.graphics.getFont() or nil
  local pulse = 0.72 + 0.28 * math.sin((time or 0) * 3.0)
  local cx = x + w / 2

  local segs = {
    { text = "F",   font = logo_fonts.flank  },
    { text = "ATE", font = logo_fonts.mid    },
    { text = "F",   font = logo_fonts.center },
    { text = "ORC", font = logo_fonts.mid    },
    { text = "E",   font = logo_fonts.flank  },
  }

  local gap = 3
  local total_w = 0
  local max_base = 0
  for i, sg in ipairs(segs) do
    local sw = (sg.font and sg.font.getWidth) and sg.font:getWidth(sg.text) or (#sg.text * 32)
    local sh = (sg.font and sg.font.getHeight) and sg.font:getHeight() or 50
    sg.w = sw
    sg.h = sh
    total_w = total_w + sw + (i < #segs and gap or 0)
    if sh > max_base then max_base = sh end
  end
  local baseline_y = y + max_base

  -- Subtle pulsing glow halo behind wordmark (clean soft rim — ZERO text-shadow ghosting!)
  love.graphics.setBlendMode("add")
  if is_splash then
    love.graphics.setColor(0.88, 0.91, 0.96, 0.14 * pulse)
    love.graphics.ellipse("fill", cx, baseline_y - max_base * 0.42, total_w * 0.58, max_base * 0.58)
  else
    love.graphics.setColor(0.86, 0.90, 0.96, 0.18 * pulse)
    love.graphics.ellipse("fill", cx, baseline_y - max_base * 0.42, total_w * 0.60, max_base * 0.62)
  end
  love.graphics.setBlendMode("alpha")

  local function draw_pass(ox, oy, r, g, b, a)
    love.graphics.setColor(r, g, b, a or 1)
    local cur_x = cx - total_w / 2
    for _, sg in ipairs(segs) do
      if sg.font and love.graphics.setFont then love.graphics.setFont(sg.font) end
      love.graphics.print(sg.text, cur_x + ox, baseline_y - sg.h + oy)
      cur_x = cur_x + sg.w + gap
    end
  end

  -- Exact Grey-Black metallic gradient wordmark on BOTH Splash & Title screens!
  -- Uses vertical scissor gradient bands so each glyph smoothly transitions Grey -> Charcoal -> Jet Black
  -- with ZERO offset double-text ghosting!
  local top_y = baseline_y - max_base
  -- 1. Single crisp soft drop shadow & subtle light upper rim
  draw_pass(0, 3, 0.0, 0.0, 0.0, is_splash and 0.42 or 0.72)
  draw_pass(0, -1, 0.95, 0.97, 1.0, is_splash and 0.34 or 0.48)

  -- 2. Smooth 6-band vertical Grey-Black gradient inside exact glyph bounds
  local stops = is_splash and {
    { 0.72, 0.75, 0.80 },
    { 0.56, 0.60, 0.66 },
    { 0.36, 0.39, 0.45 },
    { 0.18, 0.20, 0.25 },
    { 0.08, 0.09, 0.12 },
    { 0.02, 0.02, 0.03 },
  } or {
    { 0.85, 0.87, 0.91 },
    { 0.64, 0.68, 0.74 },
    { 0.42, 0.46, 0.53 },
    { 0.22, 0.25, 0.31 },
    { 0.09, 0.10, 0.14 },
    { 0.02, 0.02, 0.03 },
  }
  local bands = #stops
  local bh = math.max(1, math.ceil((max_base + 4) / bands))
  local has_scissor = love.graphics.setScissor ~= nil
  for bi, col in ipairs(stops) do
    local sy = math.floor(top_y - 1 + (bi - 1) * bh)
    if has_scissor then love.graphics.setScissor(x, sy, w, bh + 1) end
    draw_pass(0, 0, col[1], col[2], col[3], 1.0)
  end
  if has_scissor then love.graphics.setScissor() end

  -- Ornate flanking subtle metallic-gold divider rule beneath wordmark
  local ry = baseline_y + 10
  love.graphics.setColor(is_splash and 0.18 or 0.84, is_splash and 0.19 or 0.68, is_splash and 0.22 or 0.30, 0.88)
  love.graphics.setLineWidth(2)
  love.graphics.line(cx - total_w * 0.48, ry, cx - 18, ry)
  love.graphics.line(cx + 18, ry, cx + total_w * 0.48, ry)
  love.graphics.polygon("fill", cx, ry - 4, cx + 7, ry, cx, ry + 4, cx - 7, ry)

  if prev and love.graphics.setFont then love.graphics.setFont(prev) end
end

M.AVATAR_FILES = {
  vanguard   = "assets/vanguard.jpg",
  ironclad   = "assets/ironclad.jpg",
  skirmisher = "assets/skirmisher.jpg",
  arcanist   = "assets/arcanist.jpg",
  sunweaver  = "assets/sunweaver.jpg",
  warg       = "assets/warg.jpg",
}

local function has_love_gfx()
  return type(love) == "table" and love.graphics ~= nil and love.image ~= nil and love.filesystem ~= nil
end

local function load_image_safe(path)
  if not has_love_gfx() then return nil end
  if not love.filesystem.getInfo or not love.filesystem.getInfo(path) then return nil end
  local ok, img = pcall(love.graphics.newImage, path)
  if not ok or not img then return nil end
  img:setFilter("linear", "linear")
  return img
end

-- Exact magenta chroma-key + purple JPEG bleed defringe + tight bounding-box quad crop
local function load_chroma_sprite(path)
  if not has_love_gfx() then return nil end
  if not love.filesystem.getInfo or not love.filesystem.getInfo(path) then return nil end
  local ok, data = pcall(love.image.newImageData, path)
  if not ok or not data then return nil end
  local w, h = data:getDimensions()
  local min_x, min_y, max_x, max_y = w, h, 0, 0
  data:mapPixel(function(x, y, r, g, b, a)
    local rb_diff = math.abs(r - b)
    local is_mag = (r > 0.60 and b > 0.60 and g < 0.46 and rb_diff < 0.36)
      or (r > 0.49 and b > 0.49 and g < 0.33 and (r - g) > 0.25 and (b - g) > 0.25)
    if is_mag then
      return r, g, b, 0
    end
    -- Neutralize subtle magenta JPEG spill on silhouette border pixels
    if r > g + 0.14 and b > g + 0.14 and r > 0.35 and b > 0.35 then
      r = (r + g) * 0.5
      b = (b + g) * 0.5
    end
    if a > 0.08 then
      if x < min_x then min_x = x end
      if y < min_y then min_y = y end
      if x > max_x then max_x = x end
      if y > max_y then max_y = y end
    end
    return r, g, b, a
  end)
  if max_x <= min_x or max_y <= min_y then min_x, min_y, max_x, max_y = 0, 0, w - 1, h - 1 end
  local cw = max_x - min_x + 1
  local ch = max_y - min_y + 1
  local ok2, img = pcall(love.graphics.newImage, data)
  if not ok2 or not img then return nil end
  img:setFilter("linear", "linear")
  local quad = love.graphics.newQuad(min_x, min_y, cw, ch, w, h)
  return { img = img, quad = quad, w = cw, h = ch }
end

function M.init()
  if initialized or not has_love_gfx() then return end
  initialized = true
  cover_img = load_image_safe("assets/cover_art.jpg")
  for _, path in pairs(BG_FILES) do
    if not bg_cache[path] then
      bg_cache[path] = load_image_safe(path) or false
    end
  end
  for _, path in pairs(SPRITE_FILES) do
    if not raw_sprite_cache[path] then
      raw_sprite_cache[path] = load_chroma_sprite(path) or false
    end
  end
end

function M.get_cover()
  if not initialized then M.init() end
  return cover_img
end

function M.get_bg(biome_id)
  if not initialized then M.init() end
  local path = BG_FILES[biome_id] or "assets/bg_meadow.jpg"
  local v = bg_cache[path]
  return v ~= false and v or nil
end

function M.get_sprite(id)
  if not initialized then M.init() end
  local path = SPRITE_FILES[id]
  if not path then return nil end
  local v = raw_sprite_cache[path]
  return v ~= false and v or nil
end

function M.get_avatar(id)
  if not initialized then M.init() end
  local path = M.AVATAR_FILES[id] or M.AVATAR_FILES.vanguard
  local v = raw_sprite_cache[path]
  return v ~= false and v or nil
end

-- Draws an image scaled cleanly to cover (fill without stretching) the target rect
function M.draw_cover(img, x, y, w, h, alpha)
  if not img or not has_love_gfx() then return false end
  local iw, ih = img:getDimensions()
  local sc = math.max(w / iw, h / ih)
  local dw, dh = iw * sc, ih * sc
  love.graphics.push()
  love.graphics.setScissor(x, y, w, h)
  love.graphics.setColor(1, 1, 1, alpha or 1)
  love.graphics.draw(img, x + (w - dw) / 2, y + (h - dh) / 2, 0, sc, sc)
  love.graphics.setScissor()
  love.graphics.pop()
  return true
end

-- Animated cover-art atmosphere overlay (sunbeams, rotating Sorceress rune circle, Ranger bow glint, motes)
local cover_motes = nil
function M.draw_cover_fx(time, x, y, w, h)
  if not has_love_gfx() then return end
  if not cover_motes then
    cover_motes = {}
    for i = 1, 32 do
      cover_motes[i] = {
        x = (i * 0.137) % 1, y = (i * 0.241) % 1,
        vx = 0.008 + (i % 4) * 0.004, vy = -0.012 - (i % 3) * 0.007,
        r = 1.4 + (i % 3) * 0.85, gold = (i % 3 ~= 0), phase = i * 1.3,
      }
    end
  end
  love.graphics.setBlendMode("add")
  -- 1. Diagonal golden sunbeams from upper-right sky
  for i = 0, 2 do
    local sway = math.sin(time * 0.55 + i * 1.9) * w * 0.03
    local a = 0.06 + 0.03 * math.sin(time * 0.8 + i * 2.1)
    local bx = x + w * (0.58 + i * 0.14) + sway
    love.graphics.setColor(1.0, 0.88, 0.55, a)
    love.graphics.polygon("fill", bx - 28, y, bx + 42, y, bx - w * 0.16, y + h * 0.84, bx - w * 0.34, y + h * 0.84)
  end
  -- 2. Rotating golden arcane rune circle at Sorceress casting hand
  local rcx, rcy, rr = x + w * 0.48, y + h * 0.45, math.max(18, h * 0.068)
  local pulse = 0.72 + 0.28 * math.sin(time * 4.2)
  love.graphics.setColor(1.0, 0.82, 0.32, 0.22 * pulse)
  love.graphics.circle("fill", rcx, rcy, rr * 1.65)
  love.graphics.setColor(1.0, 0.90, 0.42, 0.75 * pulse)
  love.graphics.setLineWidth(2)
  love.graphics.circle("line", rcx, rcy, rr)
  love.graphics.setColor(0.98, 0.58, 0.16, 0.62 * pulse)
  love.graphics.circle("line", rcx, rcy, rr * 0.72)
  for i = 0, 5 do
    local ang = time * 0.9 + (i / 6) * math.pi * 2
    love.graphics.setColor(1.0, 0.96, 0.76, 0.9)
    love.graphics.circle("fill", rcx + math.cos(ang) * rr, rcy + math.sin(ang) * rr, 2.5)
  end
  -- 3. Cyan glint on Ranger arrow tip
  local ax, ay = x + w * 0.615, y + h * 0.51
  local ap = 0.55 + 0.45 * math.sin(time * 5.2)
  love.graphics.setColor(0.22, 0.74, 0.97, 0.42 * ap)
  love.graphics.circle("fill", ax, ay, 18)
  love.graphics.setColor(0.88, 0.97, 1.0, 0.85 * ap)
  love.graphics.circle("fill", ax, ay, 6)
  -- 4. Drifting golden ember & pollen motes
  for _, m in ipairs(cover_motes) do
    local mx = x + ((m.x + m.vx * time) % 1) * w
    local my = y + ((m.y + m.vy * time) % 1) * h
    local tw = 0.45 + 0.55 * math.sin(time * 3 + m.phase)
    if m.gold then love.graphics.setColor(1.0, 0.84, 0.36, 0.75 * tw)
    else love.graphics.setColor(0.55, 0.88, 1.0, 0.65 * tw) end
    love.graphics.circle("fill", mx, my, m.r)
  end
  love.graphics.setBlendMode("alpha")
end

return M
