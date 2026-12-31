-- Crisp Procedural Pixel-Art Sprite Generator for LÖVE2D (1px silhouette rims, zero external image deps)
local content = require("src.data.content")
local items = require("src.data.items")

local M = {}
local cache = {}

local function hex_rgb(col)
  return col[1] or 1, col[2] or 1, col[3] or 1
end

local function lighten(col, amt)
  return { math.min(1, col[1] + amt), math.min(1, col[2] + amt), math.min(1, col[3] + amt) }
end

local function darken(col, amt)
  return { math.max(0, col[1] - amt), math.max(0, col[2] - amt), math.max(0, col[3] - amt) }
end

-- Archetype pixel silhouettes (12x12 crisp chunky fantasy figures)
local MASKS = {
  melee = {
    "....oooo....",
    "...oMMMMo...",
    "...oMSSMo...",
    "..o.offo.o..",
    ".oWwoMMoGwo.",
    ".oWoMMMMoGo.",
    ".oWoMBBMoGo.",
    "..o.oMMo.o..",
    "...oM..Mo...",
    "...os..so...",
    "..obb..bbo..",
    "............",
  },
  tank = {
    "...oooooo...",
    "..oMMMMMMo..",
    "..oMwwwwMo..",
    ".o.oMSSMo.o.",
    "oGGMMMMMMGGo",
    "oGwMMMMMMwGo",
    "oGGMMMMMMGGo",
    "oGGMBBBBMGGo",
    ".oo.oMMo.oo.",
    "...oM..Mo...",
    "...od..do...",
    "..obb..bbo..",
  },
  ranged = {
    "....oooo....",
    "...oMMMMo...",
    "...oMffMo...",
    "...ofofoo...",
    "..o.offo..o.",
    ".oM.oMMo.oBo",
    ".oG.oBBo.oBo",
    "..o.oMMo.oBo",
    "...oM..Mo.o.",
    "...os..so...",
    "..obb..bbo..",
    "............",
  },
  mage = {
    ".....oo.....",
    "....oMMo....",
    "...oMMMMo...",
    "..oGMMMMGo..",
    "...oMffMo.o.",
    "..o.offo.oGo",
    "..ooMMMMooGo",
    ".oMoMMMMo.Bo",
    ".oWoMGGMo.Bo",
    "..ooMMMMo.Bo",
    "...oM..Mo...",
    "...ob..bo...",
  },
  support = {
    "....oooo....",
    "...oMwwMo...",
    "..oMwwwwMo..",
    "..oMwGGwMo..",
    "..oMwwwwMo..",
    "...oMMMMo...",
    "..o.oGGo.o..",
    "...ooMMoo...",
    "....oMMo....",
    ".....oo.....",
    "....o..o....",
    "............",
  },
  boss = {
    ".o..oooo..o.",
    "owoMSSSSMowo",
    ".oMMGGGGMMo.",
    "oMMoRRRRoMMo",
    "oMGoRwwRoGMo",
    "oMMoMMMMoMMo",
    "oGGMMMMMMGGo",
    "oGRMMMMMMRGo",
    "oMMMBBBBMMMo",
    ".o.oM..Mo.o.",
    "...oM..Mo...",
    "..obb..bbo..",
  },
  coin = {
    "...oooooo...",
    "..oGGGGGGoo.",
    ".oGGwwwwGGGo",
    ".oGGwGGwGGGo",
    ".oGGwGGwGGGo",
    ".oGGwwwwGGGo",
    "..oGGGGGGo..",
    "...oooooo...",
  },
  slag = {
    "....oooo....",
    "..ooSSSSoo..",
    ".oSSddddSSo.",
    "oSSdMSSdSSSo",
    "oSdSMMMdSSSo",
    "oSSddddddSSo",
    ".oSSddddSSo.",
    "..oooooooo..",
  },
  wild = {
    "....oooo....",
    "...oMMMMo...",
    "..oMwwwwMo..",
    ".oMwGGGGwMo.",
    "oMwGwwwwGwMo",
    ".oMwGGGGwMo.",
    "..oMwwwwMo..",
    "...oMMMMo...",
  },
  curse = {
    "...oooooo...",
    "..oMMMMMMo..",
    ".oMMRRRRMMo.",
    ".oMRoMMoRMo.",
    ".oMMRRRRMMo.",
    "..oMooooMo..",
    "...oM..Mo...",
    "....oooo....",
  },
  -- Unique per-unit & per-boss silhouettes
  warg = {
    "..o..oo..o..",
    ".oMooMMooMo.",
    ".oMSSSSSSMo.",
    "ooMfowwofMoo",
    ".oMMMMMMMMo.",
    ".oMSBBBBSMo.",
    "oM.oMMMMo.Mo",
    "...oM..Mo...",
    "..oM....Mo..",
    "..os....so..",
    ".obb....bbo.",
    "............",
  },
  knight = {
    "...oGGGGoo..",
    "..oGwwwwGo..",
    "..oGMMMMGo..",
    ".o.oMSSMo.oo",
    "oGGMMMMMMGwo",
    "oGwMMMMMMwwo",
    "oGGMBBBBMGwo",
    ".oo.oMMo..o.",
    "...oM..Mo...",
    "...os..so...",
    "..obb..bbo..",
    "............",
  },
  sunblade = {
    "...oRRRRoo..",
    "..oRGGGGGo..",
    "..oRMMMMGo..",
    ".o.oMSSMo.o.",
    "oRGGMMMMGGGo",
    "oRGMGGGMGwwG",
    "oRGGMMMMGGo.",
    ".oo.oMMo.o..",
    "...oM..Mo...",
    "...oG..Go...",
    "..obb..bbo..",
    "............",
  },
  bombardier = {
    "....oooo....",
    "...oMMMMo...",
    "...oMffMo...",
    ".oo.oSSo.oo.",
    "oMMoMMMMoGGo",
    "oMwoMBBMoGwo",
    "oMMoMMMMoGGo",
    ".oo.oMMo.oo.",
    "...oM..Mo...",
    "...od..do...",
    "..obb..bbo..",
    "............",
  },
  alchemist = {
    "....oGGoo...",
    "...oMMMMo...",
    "...oMffMo...",
    "..oo.oo.oo..",
    ".oGGoMMoMMo.",
    ".oGwoMMowMo.",
    ".oGGMBBMoMo.",
    "..oo.oo.oo..",
    "...oM..Mo...",
    "...os..so...",
    "..obb..bbo..",
    "............",
  },
  sentinel = {
    "..ooGooGoo..",
    ".oMMMMMMMMo.",
    ".oMwwGGwwMo.",
    "oo.oMSSMo.oo",
    "oGGMMMMMMGGo",
    "oGMMMMMMMGGo",
    "oGGMGGGGMGGo",
    ".oo.oMMo.oo.",
    "...oM..Mo...",
    "..oMd..dMo..",
    "..obb..bbo..",
    "............",
  },
  swarmer = {
    "............",
    "...oo..oo...",
    "..oMMooMMo..",
    ".oMRwMMwRMo.",
    "oMMMMMMMMMMo",
    ".oM.oSSo.Mo.",
    "oM..oMMo..Mo",
    "....o..o....",
    "...os..so...",
    "..ob....bo..",
    "............",
    "............",
  },
  assassin = {
    ".....oo.....",
    "....oSSo....",
    "...oSMMSo...",
    "...oMRRMo...",
    "..ooSSSSoo..",
    ".owooMMoowo.",
    ".oWoMMMMoWo.",
    "..o.oSSo.o..",
    "...oS..So...",
    "..os....so..",
    "..ob....bo..",
    "............",
  },
  mimic = {
    "..oooooooo..",
    ".oGGGGGGGGoo",
    "oGMMMMMMMMGo",
    "oGwwoMMowwGo",
    "oGMwwMMwwMGo",
    "oGGGGGGGGGG.",
    "oGoMMMMMMoGo",
    "oGMMMMMMMMGo",
    ".oGGGGGGGGo.",
    "..oM....Mo..",
    "..ob....bo..",
    "............",
  },
  reel_eater = {
    "o.o.oooo.o.o",
    "ooMMGGGGMMoo",
    ".oMMRRRRMMo.",
    "oMowwwwwwoMo",
    "oMoRRooRRoMo",
    "oMoRRRRRRoMo",
    "oMowwwwwwoMo",
    ".oMMSSSSMMo.",
    "..oM.oo.Mo..",
    ".oM..oM..Mo.",
    ".oo..oo..oo.",
    "............",
  },
  ash_colossus = {
    "..o.oooo.o..",
    ".oGMMMMMMGo.",
    "oGMoRRRRoMGo",
    "oGMoRyyRoMGo",
    "oGMMMMMMMMGo",
    "oGMSSSSSSMGo",
    "oGMoRRRRoMGo",
    ".o.oMMMMo.o.",
    "...oM..Mo...",
    "..oMs..sMo..",
    "..obb..bbo..",
    "............",
  },
  mirror_queen = {
    "....oGGo....",
    "..ooGwwGoo..",
    ".oMMoMMoMMo.",
    ".oMwMRRMwMo.",
    "..ooMMMMoo..",
    ".oMwMMMMwMo.",
    "owwoMGGMowwo",
    ".oMoMMMMoMo.",
    "..o.oMMo.o..",
    "...oM..Mo...",
    "..oMs..sMo..",
    "...oooooo...",
  },
  time_warden = {
    "..oooooooo..",
    ".oGGwwwwGGo.",
    "oGMMMMMMMMGo",
    "oGMwGwwGwMGo",
    "oGMwGGGGwMGo",
    "oGMwGwwGwMGo",
    "oGMMMMMMMMGo",
    ".oGGGGGGGGo.",
    "..o.oMMo.o..",
    "...oM..Mo...",
    "..obb..bbo..",
    "............",
  },
}

local function build_image(mask, base_color, opts)
  opts = opts or {}
  local outline_col = opts.outline
  local flip_x = opts.flipX
  local flash = opts.flash
  local h = #mask
  local w = #mask[1]
  local pad = outline_col and 1 or 0
  local img_data = love.image.newImageData(w + pad * 2, h + pad * 2)

  local col_map = {
    o = { 0.09, 0.07, 0.09, 1 },
    M = base_color,
    S = darken(base_color, 0.22),
    w = lighten(base_color, 0.42),
    G = { 0.96, 0.80, 0.28, 1 },
    R = { 0.92, 0.28, 0.28, 1 },
    W = { 0.88, 0.90, 0.94, 1 },
    B = { 0.42, 0.26, 0.16, 1 },
    b = { 0.30, 0.19, 0.12, 1 },
    d = { 0.22, 0.18, 0.24, 1 },
    s = { 0.34, 0.30, 0.36, 1 },
    f = { 0.91, 0.75, 0.59, 1 },
    y = { 1.00, 0.90, 0.25, 1 },
  }

  local function is_solid(cx, cy)
    if cx < 1 or cy < 1 or cx > w or cy > h then return false end
    local sx = flip_x and (w - cx + 1) or cx
    local ch = mask[cy]:sub(sx, sx)
    return ch ~= "." and col_map[ch] ~= nil
  end

  if outline_col then
    for y = 1, h do
      for x = 1, w do
        if not is_solid(x, y) and (is_solid(x - 1, y) or is_solid(x + 1, y) or is_solid(x, y - 1) or is_solid(x, y + 1)) then
          img_data:setPixel(x, y, outline_col[1], outline_col[2], outline_col[3], outline_col[4] or 1)
        end
      end
    end
  end

  for y = 1, h do
    for x = 1, w do
      local sx = flip_x and (w - x + 1) or x
      local ch = mask[y]:sub(sx, sx)
      local c = col_map[ch]
      if c then
        if flash then img_data:setPixel(x - 1 + pad, y - 1 + pad, 1, 0.96, 0.88, 1)
        else img_data:setPixel(x - 1 + pad, y - 1 + pad, c[1], c[2], c[3], 1) end
      end
    end
  end

  local img = love.graphics.newImage(img_data)
  img:setFilter("nearest", "nearest")
  return img
end

function M.get(id, opts)
  opts = opts or {}
  local okey = opts.outline and (opts.outline[1] .. "_" .. opts.outline[2] .. "_" .. opts.outline[3]) or "none"
  local key = tostring(id) .. "_" .. (opts.flipX and "1" or "0") .. "_" .. (opts.flash and "1" or "0") .. "_" .. okey
  if cache[key] then return cache[key] end

  local mask = MASKS.melee
  local col = { 0.86, 0.42, 0.34 }

  if id == "treasure" or id == "coin" then mask = MASKS.coin; col = { 0.96, 0.80, 0.28 }
  elseif id == "slag" then mask = MASKS.slag; col = { 0.42, 0.38, 0.44 }
  elseif id == "wild" then mask = MASKS.wild; col = { 0.38, 0.86, 0.98 }
  elseif id == "curse" then mask = MASKS.curse; col = { 0.84, 0.22, 0.48 }
  elseif MASKS[id] then
    mask = MASKS[id]
    col = (content.BOSSES[id] and content.BOSSES[id].color)
      or (content.ENEMIES[id] and content.ENEMIES[id].color)
      or (content.UNITS[id] and content.UNITS[id].color)
      or { 0.86, 0.42, 0.34 }
  elseif content.BOSSES[id] then mask = MASKS.boss; col = content.BOSSES[id].color
  elseif content.ENEMIES[id] then
    local e = content.ENEMIES[id]
    col = e.color
    if e.archetype == "shieldbearer" then mask = MASKS.tank
    elseif e.archetype == "archer" then mask = MASKS.ranged
    elseif e.archetype == "healer" or e.archetype == "summoner" or e.archetype == "disruptor" then mask = MASKS.mage
    else mask = MASKS.melee end
  elseif content.EVOLUTIONS[id] then
    local ev = content.EVOLUTIONS[id]
    local base = content.UNITS[ev.baseId]
    col = ev.color
    mask = (base and MASKS[base.id]) or MASKS[base and base.role or "melee"] or MASKS.melee
  elseif content.UNITS[id] then
    local u = content.UNITS[id]
    col = u.color
    mask = MASKS[u.role] or MASKS.melee
  elseif items.CORES[id] then mask = MASKS.wild; col = items.CORES[id].color
  elseif items.RELICS[id] then mask = MASKS.coin; col = items.RELICS[id].color
  elseif items.EQUIPMENT[id] then mask = MASKS.melee; col = items.EQUIPMENT[id].color
  end

  local img = build_image(mask, col, opts)
  cache[key] = img
  return img
end

return M
