-- LongLast LÖVE2D — Studio HD Asset Loader (Cover Art, Official Crest Logo, 4 Biome Arenas & Chroma-Keyed Sprites) + CoverFx
local M = {}

local bg_cache = {}
local raw_sprite_cache = {}
local cover_img = nil
local splash_img = nil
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
  sky_citadel       = "assets/bg_sky.jpg",
  sunken_sanctum    = "assets/bg_sunken.jpg",
  obsidian_caldera  = "assets/bg_obsidian.jpg",
  starlight_nexus   = "assets/bg_starlight.jpg",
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
  -- Classic 8 villains (original appearances restored!)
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
  -- New 8 villains (unique sprites, -59% power!)
  goblin_raider    = "assets/villain_swarmer.jpg",
  bone_crossbow    = "assets/villain_archer.jpg",
  dusk_stalker     = "assets/villain_assassin.jpg",
  plague_mender    = "assets/villain_healer.jpg",
  void_caller      = "assets/villain_summoner.jpg",
  hex_acolyte      = "assets/villain_disruptor.jpg",
  chest_mimic      = "assets/villain_mimic.jpg",
  magma_brute      = "assets/ash_colossus.jpg",
  alchemist        = "assets/alchemist.jpg",
  mire_apothecar   = "assets/alchemist.jpg",
  ember_chemist    = "assets/alchemist.jpg",
  sentinel         = "assets/sentinel.jpg",
  bastion_titan    = "assets/sentinel.jpg",
  spellbreaker     = "assets/sentinel.jpg",
  knight           = "assets/knight.jpg",
  dragon_rider     = "assets/knight.jpg",
  sky_champion     = "assets/knight.jpg",
  sunblade         = "assets/sunblade.jpg",
  dawn_emperor     = "assets/sunblade.jpg",
  solar_reaver     = "assets/sunblade.jpg",
  bombardier       = "assets/bombardier.jpg",
  siege_master     = "assets/bombardier.jpg",
  flare_gunner     = "assets/bombardier.jpg",
  treasure         = "assets/coin.jpg",
  coin             = "assets/coin.jpg",
  wild             = "assets/wild.jpg",
  gatebreaker      = "assets/gatebreaker.jpg",
  mirror_queen     = "assets/mirror_queen.jpg",
  ash_colossus     = "assets/gatebreaker.jpg",
  cinder_colossus  = "assets/ash_colossus.jpg",
  time_warden      = "assets/time_warden.jpg",
  reel_eater       = "assets/reel_eater.jpg",
}

-- Sprites drawn natively facing LEFT (enemies/bosses) so they never get flipped backwards!
local LEFT_FACING = {
  obsidian_guard = true, swarmer = true, shieldbearer = true, ash_crawler = true,
  goblin_raider = true, bone_crossbow = true, dusk_stalker = true, plague_mender = true,
  void_caller = true, hex_acolyte = true, chest_mimic = true, magma_brute = true,
  gatebreaker = true, mirror_queen = true, ash_colossus = true, cinder_colossus = true,
  time_warden = true, reel_eater = true,
}

function M.is_left_facing(id)
  return LEFT_FACING[id] == true
end

local ENEMY_TINTS = {
  -- Classic 8 villains keep their iconic tints!
  swarmer         = { 1.00, 0.86, 0.86 },
  shieldbearer    = { 0.92, 0.82, 0.88 },
  archer          = { 1.00, 0.68, 0.64 },
  cinder_bolt     = { 1.00, 0.68, 0.64 },
  disruptor       = { 0.82, 0.64, 1.00 },
  null_hexer      = { 0.82, 0.64, 1.00 },
  summoner        = { 0.72, 0.56, 1.00 },
  rift_caller     = { 0.72, 0.56, 1.00 },
  assassin        = { 0.70, 0.58, 0.86 },
  shade_blade     = { 0.70, 0.58, 0.86 },
  healer          = { 1.00, 0.82, 0.60 },
  ember_mender    = { 1.00, 0.82, 0.60 },
  mimic           = { 0.86, 0.68, 0.98 },
  shard_mimic     = { 0.86, 0.68, 0.98 },
  gatebreaker     = { 1.00, 0.54, 0.44 },
  mirror_queen    = { 0.66, 0.94, 1.00 },
  ash_colossus    = { 1.00, 0.58, 0.32 },
  time_warden     = { 0.60, 0.90, 1.00 },
  reel_eater      = { 1.00, 0.42, 0.58 },
  -- New villains & new boss render cleanly untinted
  goblin_raider   = { 1.00, 1.00, 1.00 },
  bone_crossbow   = { 1.00, 1.00, 1.00 },
  dusk_stalker    = { 1.00, 1.00, 1.00 },
  plague_mender   = { 1.00, 1.00, 1.00 },
  void_caller     = { 1.00, 1.00, 1.00 },
  hex_acolyte     = { 1.00, 1.00, 1.00 },
  chest_mimic     = { 1.00, 1.00, 1.00 },
  magma_brute     = { 1.00, 1.00, 1.00 },
  cinder_colossus = { 1.00, 1.00, 1.00 },
}

local logo_fonts = nil
local play_font = nil
local sub_font = nil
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
  -- Anime + Slotbound Hybrid: PirataOne flared blade spikes (F, F, E) + ReggaeOne dynamic anime strokes (ATE, ORC)
  logo_fonts = {
    flank  = load_font_safe("assets/fonts/PirataOne-Regular.ttf", 64),
    mid    = load_font_safe("assets/fonts/ReggaeOne-Regular.ttf", 44),
    center = load_font_safe("assets/fonts/PirataOne-Regular.ttf", 80),
  }
  play_font    = load_font_safe("assets/fonts/Cinzel-Black.ttf", 26)
  sub_font     = load_font_safe("assets/fonts/Cinzel-Black.ttf", 12)
  heading_font = load_font_safe("assets/fonts/Cinzel-Bold.ttf", 17)
end

function M.get_play_font()
  ensure_fonts()
  return play_font
end

function M.get_sub_font()
  ensure_fonts()
  return sub_font
end

function M.get_heading_font()
  ensure_fonts()
  return heading_font
end

-- Anime + Slotbound Hybrid LongLast wordmark:
--   L (1.38x PirataOne)  ONG (0.96x ReggaeOne)  L (1.72x PirataOne tallest!)  AS (0.96x ReggaeOne)  T (1.38x PirataOne)
--   Yellow-Orange mixed vertical gradient with crisp dark outline & warm pulsing glow!
function M.draw_longlast_logo(x, y, w, time, style)
  ensure_fonts()
  local is_splash = (style == "splash" or style == true)
  local prev = love.graphics.getFont and love.graphics.getFont() or nil
  local pulse = 0.72 + 0.28 * math.sin((time or 0) * 3.0)
  local cx = x + w / 2

  local segs = {
    { text = "L",   font = logo_fonts.flank  },
    { text = "ONG", font = logo_fonts.mid    },
    { text = "L",   font = logo_fonts.center },
    { text = "AS",  font = logo_fonts.mid    },
    { text = "T",   font = logo_fonts.flank  },
  }

  local gap = 2
  local total_w = 0
  local max_base = 0
  for i, sg in ipairs(segs) do
    local sw = (sg.font and sg.font.getWidth) and sg.font:getWidth(sg.text) or (#sg.text * 32)
    local bl = (sg.font and sg.font.getBaseline) and sg.font:getBaseline() or ((sg.font and sg.font.getHeight) and (sg.font:getHeight() * 0.80) or 40)
    sg.w = sw
    sg.base = bl
    total_w = total_w + sw + (i < #segs and gap or 0)
    if bl > max_base then max_base = bl end
  end
  local baseline_y = y + max_base

  -- Ultra-subtle ambient sunlight glow behind wordmark (no hard oval sticker!)
  love.graphics.setBlendMode("add")
  love.graphics.setColor(1.0, 0.72, 0.22, 0.055 * pulse)
  love.graphics.ellipse("fill", cx, baseline_y - max_base * 0.42, total_w * 0.56, max_base * 0.56)
  love.graphics.setColor(1.0, 0.80, 0.30, 0.045 * pulse)
  love.graphics.ellipse("fill", cx, baseline_y - max_base * 0.42, total_w * 0.40, max_base * 0.40)
  love.graphics.setBlendMode("alpha")

  local function draw_pass(ox, oy, r, g, b, a)
    love.graphics.setColor(r, g, b, a or 1)
    local cur_x = cx - total_w / 2
    for _, sg in ipairs(segs) do
      if sg.font and love.graphics.setFont then love.graphics.setFont(sg.font) end
      love.graphics.print(sg.text, cur_x + ox, baseline_y - sg.base + oy)
      cur_x = cur_x + sg.w + gap
    end
  end

  -- 1. Crisp forged dark blade outline + deep drop shadow
  draw_pass(0, 4, 0.08, 0.04, 0.02, 0.88)
  draw_pass(-1.4, 0, 0.08, 0.05, 0.03, 0.94)
  draw_pass(1.4, 0, 0.08, 0.05, 0.03, 0.94)
  draw_pass(0, -1.4, 0.08, 0.05, 0.03, 0.92)
  draw_pass(0, 1.4, 0.08, 0.05, 0.03, 0.92)

  -- Helper: convert virtual/world rect into raw screen pixels for LÖVE2D setScissor()!
  local function scissor_world(sx, sy, sw, sh)
    if not love.graphics.setScissor then return end
    if love.graphics.transformPoint then
      local x1, y1 = love.graphics.transformPoint(sx, sy)
      local x2, y2 = love.graphics.transformPoint(sx + sw, sy + sh)
      local rx = math.floor(math.min(x1, x2))
      local ry = math.floor(math.min(y1, y2))
      local rw = math.max(1, math.ceil(math.abs(x2 - x1)))
      local rh = math.max(1, math.ceil(math.abs(y2 - y1)))
      love.graphics.setScissor(rx, ry, rw, rh)
    else
      love.graphics.setScissor(sx, sy, sw, sh)
    end
  end

  -- 2. Smooth 6-band vertical Yellow -> Amber -> Fiery Orange gradient inside glyphs!
  local top_y = baseline_y - max_base
  local stops = {
    { 1.00, 0.96, 0.62 },
    { 1.00, 0.88, 0.30 },
    { 1.00, 0.72, 0.18 },
    { 0.98, 0.54, 0.12 },
    { 0.91, 0.35, 0.05 },
    { 0.72, 0.22, 0.04 },
  }
  local bands = #stops
  local bh = math.max(1, math.ceil((max_base + 14) / bands))
  local has_scissor = love.graphics.setScissor ~= nil
  for bi, col in ipairs(stops) do
    local sy = math.floor(top_y - 2 + (bi - 1) * bh)
    if has_scissor then scissor_world(x, sy, w, bh + 1) end
    draw_pass(0, 0, col[1], col[2], col[3], 1.0)
  end
  if has_scissor then love.graphics.setScissor() end

  -- Ornate flanking gold-orange divider rule beneath wordmark
  local ry = baseline_y + 10
  love.graphics.setColor(0.98, 0.68, 0.16, 0.92)
  love.graphics.setLineWidth(2)
  love.graphics.line(cx - total_w * 0.48, ry, cx - 18, ry)
  love.graphics.line(cx + 18, ry, cx + total_w * 0.48, ry)
  love.graphics.polygon("fill", cx, ry - 4, cx + 7, ry, cx, ry + 4, cx - 7, ry)

  if prev and love.graphics.setFont then love.graphics.setFont(prev) end
end

-- Faceted glowing Ember diamond crystal icon for the homepage wallet pill
function M.draw_ember_gem(cx, cy, r, time)
  local pulse = 0.72 + 0.28 * math.sin((time or 0) * 3.8)
  love.graphics.setBlendMode("add")
  love.graphics.setColor(1.0, 0.56, 0.12, 0.28 * pulse)
  love.graphics.circle("fill", cx, cy, r * 1.65)
  love.graphics.setBlendMode("alpha")
  -- Outer deep orange crystal
  love.graphics.setColor(0.95, 0.36, 0.05, 1)
  love.graphics.polygon("fill", cx, cy - r * 1.15, cx + r * 0.85, cy, cx, cy + r * 1.15, cx - r * 0.85, cy)
  -- Bright molten-gold upper facets
  love.graphics.setColor(1.0, 0.82, 0.26, 1)
  love.graphics.polygon("fill", cx, cy - r * 1.15, cx + r * 0.85, cy, cx, cy + r * 0.1)
  love.graphics.setColor(1.0, 0.94, 0.58, 1)
  love.graphics.polygon("fill", cx, cy - r * 1.15, cx, cy + r * 0.1, cx - r * 0.85, cy)
  -- Crisp dark outline + inner specular glint
  love.graphics.setColor(0.16, 0.07, 0.03, 0.9)
  love.graphics.setLineWidth(1.2)
  love.graphics.polygon("line", cx, cy - r * 1.15, cx + r * 0.85, cy, cx, cy + r * 1.15, cx - r * 0.85, cy)
  love.graphics.setColor(1, 1, 0.94, 0.95)
  love.graphics.circle("fill", cx - r * 0.22, cy - r * 0.38, math.max(1.2, r * 0.20))
end

-- Faceted cyan-sapphire hexagonal Astral Gem icon (distinct from orange Ember diamond)
function M.draw_astral_gem(cx, cy, r, time)
  local pulse = 0.72 + 0.28 * math.sin((time or 0) * 3.4 + 1.1)
  love.graphics.setBlendMode("add")
  love.graphics.setColor(0.18, 0.78, 1.0, 0.26 * pulse)
  love.graphics.circle("fill", cx, cy, r * 1.55)
  love.graphics.setBlendMode("alpha")
  local w, h1, h2 = r * 0.88, r * 0.56, r * 1.08
  -- Outer deep sapphire hexagon
  love.graphics.setColor(0.06, 0.42, 0.78, 1)
  love.graphics.polygon("fill", cx, cy - h2, cx + w, cy - h1, cx + w, cy + h1, cx, cy + h2, cx - w, cy + h1, cx - w, cy - h1)
  -- Left upper bright cyan facet
  love.graphics.setColor(0.46, 0.90, 1.0, 1)
  love.graphics.polygon("fill", cx, cy - h2, cx, cy, cx - w, cy - h1)
  -- Right upper sky-blue facet
  love.graphics.setColor(0.18, 0.74, 0.98, 1)
  love.graphics.polygon("fill", cx, cy - h2, cx + w, cy - h1, cx, cy)
  -- Inner flat crown table glint
  love.graphics.setColor(0.84, 0.98, 1.0, 0.9)
  love.graphics.polygon("fill", cx, cy - h2 * 0.55, cx + w * 0.45, cy - h1 * 0.45, cx, cy + h2 * 0.15, cx - w * 0.45, cy - h1 * 0.45)
  -- Crisp dark navy outline + specular spark
  love.graphics.setColor(0.04, 0.14, 0.26, 0.92)
  love.graphics.setLineWidth(1.2)
  love.graphics.polygon("line", cx, cy - h2, cx + w, cy - h1, cx + w, cy + h1, cx, cy + h2, cx - w, cy + h1, cx - w, cy - h1)
  love.graphics.setColor(1, 1, 1, 0.95)
  love.graphics.circle("fill", cx - r * 0.25, cy - r * 0.35, math.max(1.1, r * 0.18))
end

-- Crisp stamped metallic gold Valor Coin icon (distinct circular coin)
function M.draw_valor_coin(cx, cy, r, time)
  local pulse = 0.72 + 0.28 * math.sin((time or 0) * 3.0 + 2.2)
  love.graphics.setBlendMode("add")
  love.graphics.setColor(1.0, 0.84, 0.20, 0.22 * pulse)
  love.graphics.circle("fill", cx, cy, r * 1.48)
  love.graphics.setBlendMode("alpha")
  -- Dark bronze outer rim
  love.graphics.setColor(0.28, 0.17, 0.03, 1)
  love.graphics.circle("fill", cx, cy, r * 1.04)
  -- Rich golden bevel edge
  love.graphics.setColor(0.86, 0.58, 0.08, 1)
  love.graphics.circle("fill", cx, cy, r * 0.95)
  -- Bright warm gold face
  love.graphics.setColor(1.0, 0.84, 0.24, 1)
  love.graphics.circle("fill", cx, cy - r * 0.05, r * 0.76)
  -- Embossed inner ring
  love.graphics.setColor(0.68, 0.42, 0.05, 0.85)
  love.graphics.setLineWidth(1.1)
  love.graphics.circle("line", cx, cy, r * 0.68)
  -- Center star/diamond stamp
  love.graphics.setColor(0.92, 0.62, 0.08, 0.95)
  love.graphics.polygon("fill", cx, cy - r * 0.38, cx + r * 0.26, cy, cx, cy + r * 0.38, cx - r * 0.26, cy)
  love.graphics.setColor(1.0, 0.98, 0.72, 0.92)
  love.graphics.polygon("fill", cx, cy - r * 0.38, cx + r * 0.12, cy - r * 0.06, cx - r * 0.18, cy)
  -- Upper specular highlight arc
  love.graphics.setColor(1.0, 0.98, 0.80, 0.80)
  love.graphics.ellipse("fill", cx - r * 0.18, cy - r * 0.44, r * 0.34, r * 0.14)
end

-- Royal Forge Box 3-currency bundle icon (Ember + Astral Gem + Valor Coin)
function M.draw_royal_box(cx, cy, r, time)
  local pulse = 0.70 + 0.30 * math.sin((time or 0) * 3.2)
  love.graphics.setBlendMode("add")
  love.graphics.setColor(0.75, 0.50, 0.98, 0.26 * pulse)
  love.graphics.circle("fill", cx, cy, r * 1.6)
  love.graphics.setBlendMode("alpha")
  local sr = r * 0.56
  M.draw_ember_gem(cx - r * 0.48, cy - r * 0.28, sr, time)
  M.draw_astral_gem(cx + r * 0.48, cy - r * 0.28, sr, time)
  M.draw_valor_coin(cx, cy + r * 0.40, sr * 0.98, time)
end

-- Smart currency icon selector for Store packs
function M.draw_pack_icon(pk, cx, cy, r, time)
  if type(pk) == "table" then
    local e = tonumber(pk.embers) or 0
    local g = tonumber(pk.gems) or 0
    local c = tonumber(pk.coins) or 0
    if (e > 0 and g > 0) or (e > 0 and c > 0) or (g > 0 and c > 0) then
      M.draw_royal_box(cx, cy, r, time)
      return
    elseif g > 0 then
      M.draw_astral_gem(cx, cy, r, time)
      return
    elseif c > 0 then
      M.draw_valor_coin(cx, cy, r, time)
      return
    end
  end
  M.draw_ember_gem(cx, cy, r, time)
end

local function format_int(n)
  local s = tostring(math.max(0, math.floor(tonumber(n) or 0)))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end

-- Polished AAA fantasy capsule wallet pill for the homepage top-right Ember counter
function M.draw_ember_pill(ex, ey, ew, eh, amount, time)
  ensure_fonts()
  local r = eh * 0.50
  local cy = ey + r
  local gx = ex + r + 1
  local px = ex + ew - r - 1

  -- 1. Crisp grounding shadow under capsule (no spill into neighboring buttons)
  love.graphics.setColor(0, 0, 0, 0.58)
  love.graphics.rectangle("fill", ex, ey + 1, ew, eh, r, r)

  -- 2. Outer dark iron rim (eliminates any ghosting/bleed from underlying artwork)
  love.graphics.setColor(0.06, 0.04, 0.03, 1.0)
  love.graphics.rectangle("fill", ex - 1, ey - 1, ew + 2, eh + 2, r + 1, r + 1)

  -- 3. Brushed gold outer bevel frame
  love.graphics.setColor(0.76, 0.52, 0.14, 1.0)
  love.graphics.rectangle("fill", ex, ey, ew, eh, r, r)
  -- Bright upper lip highlight on the gold bezel
  love.graphics.setColor(1.0, 0.86, 0.42, 0.95)
  love.graphics.setLineWidth(1.6)
  love.graphics.rectangle("line", ex + 0.8, ey + 0.8, ew - 1.6, eh - 1.6, r - 0.8, r - 0.8)

  -- 4. Recessed dark obsidian-bronze pill interior
  local pad = 2.6
  local ix, iy, iw, ih = ex + pad, ey + pad, ew - pad * 2, eh - pad * 2
  local ir = ih * 0.50
  love.graphics.setColor(0.08, 0.06, 0.05, 1.0)
  love.graphics.rectangle("fill", ix, iy, iw, ih, ir, ir)
  -- Subtle warm upper glass sheen inside pill
  love.graphics.setColor(0.28, 0.20, 0.10, 0.42)
  love.graphics.rectangle("fill", ix + 3, iy + 1.5, iw - 6, ih * 0.44, ir * 0.8, ir * 0.8)
  -- Faint inner bronze groove
  love.graphics.setColor(0.45, 0.31, 0.11, 0.55)
  love.graphics.setLineWidth(1.0)
  love.graphics.rectangle("line", ix + 0.5, iy + 0.5, iw - 1, ih - 1, ir, ir)

  -- 5. Left circular inlaid socket + pulsing faceted Ember crystal
  local sr = eh * 0.37
  love.graphics.setColor(0.04, 0.03, 0.02, 1.0)
  love.graphics.circle("fill", gx, cy, sr + 1.5)
  love.graphics.setColor(0.82, 0.58, 0.16, 0.85)
  love.graphics.setLineWidth(1.2)
  love.graphics.circle("line", gx, cy, sr + 1.2)
  love.graphics.setColor(0.18, 0.10, 0.04, 1.0)
  love.graphics.circle("fill", gx, cy, sr - 0.5)
  M.draw_ember_gem(gx, cy, eh * 0.255, time)

  -- 6. Right circular metallic gold '+' button (crisp vector cross, zero font misalignment!)
  local br = eh * 0.34
  love.graphics.setColor(0.04, 0.03, 0.02, 1.0)
  love.graphics.circle("fill", px, cy, br + 1.6)
  love.graphics.setColor(0.76, 0.48, 0.05, 1.0)
  love.graphics.circle("fill", px, cy, br)
  love.graphics.setColor(1.0, 0.80, 0.18, 1.0)
  love.graphics.circle("fill", px, cy - 0.7, br * 0.88)
  -- Top specular crescent on '+' cap
  love.graphics.setColor(1.0, 0.96, 0.72, 0.70)
  love.graphics.ellipse("fill", px, cy - br * 0.34, br * 0.52, br * 0.24)
  -- Crisp dark vector '+' cross
  local cw = math.max(2.4, eh * 0.075)
  local cl = br * 1.05
  love.graphics.setColor(0.14, 0.08, 0.02, 1.0)
  love.graphics.rectangle("fill", px - cl / 2, cy - cw / 2, cl, cw, 1, 1)
  love.graphics.rectangle("fill", px - cw / 2, cy - cl / 2, cw, cl, 1, 1)

  -- 7. Bold centered Ember count with subtle shadow
  local txt = format_int(amount)
  local prev = love.graphics.getFont and love.graphics.getFont() or nil
  local fnt = heading_font or prev
  if fnt and love.graphics.setFont then love.graphics.setFont(fnt) end
  local fh_txt = fnt and fnt.getHeight and fnt:getHeight() or 14
  local tx = gx + sr + 4
  local tw = math.max(10, (px - br - 4) - tx)
  local ty = cy - math.floor(fh_txt * 0.50)
  love.graphics.setColor(0.05, 0.03, 0.01, 0.92)
  love.graphics.printf(txt, tx, ty + 1.5, tw, "center")
  love.graphics.setColor(1.0, 0.95, 0.76, 1.0)
  love.graphics.printf(txt, tx, ty, tw, "center")
  if prev and love.graphics.setFont then love.graphics.setFont(prev) end
end

-- Ornate metallic Settings gear icon (double bevelled brass-gold ring + crisp 8-tooth gear + luminous hub!)
function M.draw_gear_icon(cx, cy, r, col)
  local c = col or { 1.0, 0.93, 0.72, 1 }
  -- Subtle dark shadow backing for crisp contrast
  love.graphics.setColor(0.05, 0.07, 0.12, 0.75)
  love.graphics.circle("fill", cx, cy + 1, r * 0.92)
  love.graphics.setColor(c[1], c[2], c[3], c[4] or 1)
  local outer = r * 1.00
  local inner = r * 0.64
  for i = 0, 7 do
    local ang = (i / 8) * math.pi * 2
    local tx = cx + math.cos(ang) * outer
    local ty = cy + math.sin(ang) * outer
    love.graphics.push()
    love.graphics.translate(tx, ty)
    love.graphics.rotate(ang)
    love.graphics.rectangle("fill", -r * 0.22, -r * 0.20, r * 0.44, r * 0.40)
    love.graphics.pop()
  end
  love.graphics.circle("fill", cx, cy, inner)
  love.graphics.setColor(0.08, 0.11, 0.18, 1)
  love.graphics.circle("fill", cx, cy, r * 0.30)
end

M.AVATAR_FILES = {
  vanguard       = "assets/vanguard.jpg",
  ironclad       = "assets/ironclad.jpg",
  skirmisher     = "assets/skirmisher.jpg",
  arcanist       = "assets/arcanist.jpg",
  sunweaver      = "assets/sunweaver.jpg",
  warg           = "assets/warg.jpg",
  obsidian_guard = "assets/orc.jpg",
  venom_stalker  = "assets/skirmisher.jpg",
  rift_berserker = "assets/vanguard.jpg",
  alpha_dire     = "assets/warg.jpg",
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
    if a > 0.25 then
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

-- Fast progressive splash loader: shows cover art & LongLast logo on frame 1 (zero black screen!)
local load_queue = nil
local load_index = 0
local fast_inited = false

local function ensure_queue()
  if load_queue then return end
  load_queue = {}
  local seen = {}
  for _, path in pairs(BG_FILES) do
    if not seen[path] then
      seen[path] = true
      load_queue[#load_queue + 1] = { kind = "bg", path = path }
    end
  end
  for _, path in pairs(SPRITE_FILES) do
    if not seen[path] then
      seen[path] = true
      load_queue[#load_queue + 1] = { kind = "sprite", path = path }
    end
  end
end

function M.init_fast()
  if fast_inited then return end
  fast_inited = true
  ensure_fonts()
  if has_love_gfx() then
    if not splash_img then splash_img = load_image_safe("assets/splash_cover.jpg") end
    if not cover_img then cover_img = load_image_safe("assets/cover_art.jpg") end
  end
  ensure_queue()
end

function M.load_next_step()
  if not fast_inited then M.init_fast() end
  if not has_love_gfx() then initialized = true; return true, 1 end
  ensure_queue()
  if load_index >= #load_queue then initialized = true; return true, 1 end
  load_index = load_index + 1
  local job = load_queue[load_index]
  if job.kind == "bg" and not bg_cache[job.path] then
    bg_cache[job.path] = load_image_safe(job.path) or false
  elseif job.kind == "sprite" and not raw_sprite_cache[job.path] then
    raw_sprite_cache[job.path] = load_chroma_sprite(job.path) or false
  end
  local done = load_index >= #load_queue
  if done then initialized = true end
  return done, load_index / math.max(1, #load_queue)
end

function M.get_load_progress()
  if initialized then return 1 end
  if not load_queue or #load_queue == 0 then return 0 end
  return load_index / #load_queue
end

function M.is_ready()
  return initialized
end

function M.init()
  if initialized or not has_love_gfx() then return end
  M.init_fast()
  while not M.load_next_step() do end
  initialized = true
end

function M.get_cover()
  if not fast_inited then M.init_fast() end
  return cover_img
end

function M.get_splash()
  if not fast_inited then M.init_fast() end
  return splash_img or cover_img
end

function M.get_bg(biome_id)
  if not has_love_gfx() then return nil end
  local path = BG_FILES[biome_id] or "assets/bg_meadow.jpg"
  if bg_cache[path] == nil then
    bg_cache[path] = load_image_safe(path) or false
  end
  local v = bg_cache[path]
  return v ~= false and v or nil
end

function M.get_sprite(id)
  if not has_love_gfx() then return nil end
  local path = SPRITE_FILES[id]
  if not path then return nil end
  if raw_sprite_cache[path] == nil then
    raw_sprite_cache[path] = load_chroma_sprite(path) or false
  end
  local v = raw_sprite_cache[path]
  return v ~= false and v or nil
end

function M.get_avatar(id)
  if not has_love_gfx() then return nil end
  local path = M.AVATAR_FILES[id] or M.AVATAR_FILES.vanguard
  if raw_sprite_cache[path] == nil then
    raw_sprite_cache[path] = load_chroma_sprite(path) or false
  end
  local v = raw_sprite_cache[path]
  return v ~= false and v or nil
end

function M.draw_fill(img, x, y, w, h, alpha)
  if not img or not has_love_gfx() then return false end
  local iw, ih = img:getDimensions()
  love.graphics.setColor(1, 1, 1, alpha or 1)
  love.graphics.draw(img, x, y, 0, w / iw, h / ih)
  return true
end

-- Draws an image scaled cleanly to cover (fill without stretching) the target rect.
-- Converts world rect to screen pixels via transformPoint so scaled fullscreen NEVER mis-clips!
function M.draw_cover(img, x, y, w, h, alpha)
  if not img or not has_love_gfx() then return false end
  local iw, ih = img:getDimensions()
  local sc = math.max(w / iw, h / ih)
  local dw, dh = iw * sc, ih * sc
  love.graphics.push()
  if love.graphics.setScissor then
    if love.graphics.transformPoint then
      local x1, y1 = love.graphics.transformPoint(x, y)
      local x2, y2 = love.graphics.transformPoint(x + w, y + h)
      local rx = math.floor(math.min(x1, x2))
      local ry = math.floor(math.min(y1, y2))
      local rw = math.max(1, math.ceil(math.abs(x2 - x1)))
      local rh = math.max(1, math.ceil(math.abs(y2 - y1)))
      love.graphics.setScissor(rx, ry, rw, rh)
    else
      love.graphics.setScissor(x, y, w, h)
    end
  end
  love.graphics.setColor(1, 1, 1, alpha or 1)
  love.graphics.draw(img, x + (w - dw) / 2, y + (h - dh) / 2, 0, sc, sc)
  if love.graphics.setScissor then love.graphics.setScissor() end
  love.graphics.pop()
  return true
end

-- Animated breathing cover-art renderer (gentle living parallax + slow zoom sway)
function M.draw_cover_animated(img, x, y, w, h, time, alpha)
  if not img or not has_love_gfx() then return false end
  local iw, ih = img:getDimensions()
  local breath = 1.018 + 0.018 * math.sin((time or 0) * 0.65)
  local sc = math.max(w / iw, h / ih) * breath
  local dw, dh = iw * sc, ih * sc
  local ox = math.sin((time or 0) * 0.42) * w * 0.008
  local oy = math.cos((time or 0) * 0.58) * h * 0.006
  love.graphics.push()
  if love.graphics.setScissor then
    if love.graphics.transformPoint then
      local x1, y1 = love.graphics.transformPoint(x, y)
      local x2, y2 = love.graphics.transformPoint(x + w, y + h)
      love.graphics.setScissor(math.floor(math.min(x1, x2)), math.floor(math.min(y1, y2)), math.max(1, math.ceil(math.abs(x2 - x1))), math.max(1, math.ceil(math.abs(y2 - y1))))
    else
      love.graphics.setScissor(x, y, w, h)
    end
  end
  love.graphics.setColor(1, 1, 1, alpha or 1)
  love.graphics.draw(img, x + (w - dw) / 2 + ox, y + (h - dh) / 2 + oy, 0, sc, sc)
  if love.graphics.setScissor then love.graphics.setScissor() end
  love.graphics.pop()
  return true
end

-- Atmospheric splash particles aligned to the uploaded hero-vs-opponent clash splash_cover.jpg!
function M.draw_splash_fx(time, x, y, w, h)
  if not has_love_gfx() then return end
  love.graphics.setBlendMode("add")
  -- Center golden-vs-crimson-and-emerald clash pulse (matches Plague Doctor poison stream!)
  local cx, cy = x + w * 0.50, y + h * 0.515
  local cp = 0.55 + 0.45 * math.sin(time * 4.2)
  love.graphics.setColor(1.0, 0.86, 0.48, 0.24 * cp)
  love.graphics.circle("fill", cx, cy, 26 + 8 * cp)
  love.graphics.setColor(0.96, 0.26, 0.34, 0.14 * cp)
  love.graphics.circle("fill", cx + 14, cy - 4, 22 + 6 * cp)
  love.graphics.setColor(0.28, 0.96, 0.38, 0.18 * cp)
  love.graphics.circle("fill", x + w * 0.862, y + h * 0.525, 16 + 5 * cp)
  -- Castle floating golden rune ring subtle twinkle sparks
  for i = 0, 7 do
    local a = time * 0.8 + (i / 8) * math.pi * 2
    local rx = x + w * (0.375 + math.cos(a) * 0.105)
    local ry = y + h * (0.105 + math.sin(a) * 0.045)
    love.graphics.setColor(1.0, 0.94, 0.65, 0.55 + 0.4 * math.sin(time * 3 + i))
    love.graphics.circle("fill", rx, ry, 1.8)
  end
  -- Drifting gold, crimson & emerald clash embers
  for i = 1, 22 do
    local mx = x + ((i * 0.173 + time * (0.01 + (i % 3) * 0.004)) % 1) * w
    local my = y + ((i * 0.291 - time * (0.018 + (i % 4) * 0.005)) % 1) * h
    local tw = 0.45 + 0.55 * math.sin(time * 3.2 + i)
    if i % 3 == 0 then love.graphics.setColor(0.38, 0.98, 0.46, 0.62 * tw)
    elseif i % 2 == 0 then love.graphics.setColor(1.0, 0.80, 0.34, 0.60 * tw)
    else love.graphics.setColor(0.98, 0.32, 0.38, 0.56 * tw) end
    love.graphics.circle("fill", mx, my, 1.4 + (i % 3) * 0.6)
  end
  love.graphics.setBlendMode("alpha")
end

-- Subtle INDIVIDUAL character alive animations aligned precisely to ALL 6 characters in the NEW cover_art.jpg!
-- 1. Sorceress (staff flame + casting hand)   2. Golden Knight (glowing rune sword glint)
-- 3. Elf Archer (cyan arrow shimmer)          4. Siege Golem (chest furnace + visor + hammer ember)
-- 5. Orc Raider (molten axe flicker)          6. Shadow Necromancer (twin swirling void orbs)
local cover_motes = nil
function M.draw_cover_fx(time, x, y, w, h)
  if not has_love_gfx() then return end
  if not cover_motes then
    cover_motes = {}
    for i = 1, 18 do
      cover_motes[i] = { phase = i * 1.37, r = 1.0 + (i % 2) * 0.6, kind = i % 3 }
    end
  end
  love.graphics.setBlendMode("add")

  -- 1. Sorceress (supporting hero — calm golden staff & buffing hand aura)
  local sp = 0.58 + 0.42 * math.sin(time * 2.8)
  love.graphics.setColor(1.0, 0.78, 0.32, 0.16 * sp)
  love.graphics.circle("fill", x + w * 0.056, y + h * 0.258, math.max(12, h * 0.040))
  love.graphics.setColor(1.0, 0.92, 0.58, 0.34 * sp)
  love.graphics.circle("fill", x + w * 0.056, y + h * 0.258, math.max(5, h * 0.014))
  love.graphics.setColor(1.0, 0.84, 0.44, 0.18 * (0.62 + 0.38 * math.sin(time * 2.4 + 1.0)))
  love.graphics.circle("fill", x + w * 0.175, y + h * 0.278, math.max(9, h * 0.026))

  -- 2. Golden Knight (BIG aggressive centerpiece — fierce rune sword glint & visor glint)
  local kf = (time * 0.52) % 1
  local kx = x + w * (0.195 + kf * 0.183)
  local ky = y + h * (0.565 + kf * 0.155)
  local ka = math.sin(kf * math.pi)
  love.graphics.setColor(1.0, 0.96, 0.76, 0.88 * ka)
  love.graphics.setLineWidth(2.6)
  love.graphics.line(kx - 6, ky + 5, kx + 6, ky - 5)
  love.graphics.setColor(1.0, 0.80, 0.24, 0.26 * (0.55 + 0.45 * math.sin(time * 3.8)))
  love.graphics.circle("fill", x + w * 0.285, y + h * 0.642, math.max(14, h * 0.040))
  love.graphics.setColor(1.0, 0.84, 0.36, 0.18 * (0.5 + 0.5 * math.sin(time * 4.4)))
  love.graphics.circle("fill", x + w * 0.276, y + h * 0.242, math.max(7, h * 0.017))

  -- 3. Elf Archer (supporting hero — calm subtle emerald/silver bow glint)
  local ap = 0.55 + 0.45 * math.sin(time * 3.0)
  love.graphics.setColor(0.32, 0.88, 0.62, 0.22 * ap)
  love.graphics.circle("fill", x + w * 0.388, y + h * 0.408, math.max(6, h * 0.015))

  -- 4. Siege Golem (BIG aggressive centerpiece — roaring chest furnace, eyes & shoulder hammer ember)
  local gp = 0.45 + 0.55 * math.sin(time * 3.4)
  love.graphics.setColor(1.0, 0.48, 0.10, 0.34 * gp)
  love.graphics.circle("fill", x + w * 0.732, y + h * 0.358, math.max(15, h * 0.046))
  love.graphics.setColor(1.0, 0.76, 0.22, 0.44 * gp)
  love.graphics.circle("fill", x + w * 0.719, y + h * 0.215, math.max(5, h * 0.015))
  local hmp = 0.48 + 0.52 * math.sin(time * 3.9 + 0.8)
  love.graphics.setColor(1.0, 0.52, 0.12, 0.26 * hmp)
  love.graphics.circle("fill", x + w * 0.822, y + h * 0.128, math.max(11, h * 0.030))

  -- 5. Orc Raider (supporting guard — gentle molten battleaxe edge glow)
  local op = 0.58 + 0.42 * math.sin(time * 2.9 + 0.4)
  love.graphics.setColor(1.0, 0.52, 0.16, 0.18 * op)
  love.graphics.circle("fill", x + w * 0.558, y + h * 0.548, math.max(8, h * 0.022))

  -- 6. Plague Doctor (supporting alchemist — glowing emerald green potion flask & vapor + belt vials)
  do
    local ox, oy = x + w * 0.858, y + h * 0.495
    local np = 0.58 + 0.42 * math.sin(time * 2.8)
    love.graphics.setColor(0.28, 0.96, 0.36, 0.28 * np)
    love.graphics.circle("fill", ox, oy, math.max(10, h * 0.028))
    love.graphics.setColor(0.55, 1.0, 0.58, 0.42 * np)
    love.graphics.circle("fill", x + w * 0.878, y + h * 0.610, math.max(4, h * 0.012))
    love.graphics.circle("fill", x + w * 0.902, y + h * 0.635, math.max(3.5, h * 0.010))
    for k = 0, 2 do
      local ang = time * 1.7 + (k / 3) * math.pi * 2
      local rr = math.max(5, h * 0.016)
      love.graphics.circle("fill", ox + math.cos(ang) * rr, oy - h * 0.01 + math.sin(ang) * rr * 0.7, 1.4)
    end
  end

  -- Subtle drifting castle rune sparks & tiny character embers
  for i = 0, 5 do
    local ang = time * 0.5 + (i / 6) * math.pi * 2
    love.graphics.setColor(1.0, 0.92, 0.58, 0.46 + 0.32 * math.sin(time * 2.4 + i))
    love.graphics.circle("fill", x + w * (0.535 + math.cos(ang) * 0.14), y + h * (0.048 + math.sin(ang) * 0.032), 1.4)
  end
  for _, m in ipairs(cover_motes) do
    local t = (time * 0.24 + m.phase * 0.17) % 1
    local fade = math.sin(t * math.pi)
    if m.kind == 0 then
      love.graphics.setColor(1.0, 0.80, 0.34, 0.42 * fade)
      love.graphics.circle("fill", x + w * (0.056 + math.sin(m.phase + t * 4) * 0.015), y + h * (0.258 - t * 0.09), m.r)
    elseif m.kind == 1 then
      love.graphics.setColor(1.0, 0.46, 0.14, 0.54 * fade)
      love.graphics.circle("fill", x + w * (0.735 + math.sin(m.phase + t * 3) * 0.024), y + h * (0.358 - t * 0.15), m.r + 0.3)
    else
      love.graphics.setColor(0.36, 0.97, 0.42, 0.44 * fade)
      love.graphics.circle("fill", x + w * (0.858 + math.cos(m.phase + t * 4) * 0.020), y + h * (0.48 - t * 0.09), m.r)
    end
  end
  love.graphics.setBlendMode("alpha")
end

return M
