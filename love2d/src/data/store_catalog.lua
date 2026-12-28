-- FATEFORGE LÖVE2D — Store Catalog (8 Heroes, 6 Paid Emotes, 8 Dual-Color Adaptive Themes)
local M = {}

M.ITEMS = {
  -- Collectible Heroes (earned Embers — zero real money)
  { id = "hero_ironclad",    type = "character", sprite = "ironclad",       unitId = "ironclad",   name = "Lionheart Paladin", cost = 40, desc = "Heavy steel & gold guardian with lion shield." },
  { id = "hero_warchief",    type = "character", sprite = "obsidian_guard", unitId = "ironclad",   name = "Iron Warchief",     cost = 55, desc = "Armored orc mercenary with crimson shield." },
  { id = "hero_valkyrie",    type = "character", sprite = "vanguard",       unitId = "vanguard",   name = "Dawn Valkyrie",     cost = 65, desc = "Radiant frontline knight with holy ward." },
  { id = "hero_pyromancer",  type = "character", sprite = "arcanist",       unitId = "arcanist",   name = "Ember Sovereign",   cost = 70, desc = "Crimson battle sorceress wielding arcane fire." },
  { id = "hero_shadowblade", type = "character", sprite = "venom_stalker",  unitId = "skirmisher", name = "Night Stalker",     cost = 75, desc = "Swift hooded ranger with venom crits." },
  { id = "hero_berserker",   type = "character", sprite = "rift_berserker", unitId = "vanguard",   name = "Rift Reaver",       cost = 80, desc = "Ferocious crimson berserker for crit chains." },
  { id = "hero_seraph",      type = "character", sprite = "sunweaver",      unitId = "wisp",       name = "Solar Seraph",      cost = 85, desc = "Luminous spirit healer with protective wards." },
  { id = "hero_alpha",       type = "character", sprite = "alpha_dire",     unitId = "warg",       name = "Alpha Warglord",    cost = 90, desc = "Relentless beast-rider with lifesteal strikes." },
  -- Paid Battle Emotes
  { id = "emote_crown", type = "emote", label = "KING!", name = "KING! Emote", cost = 25, desc = "Royal golden crown taunt." },
  { id = "emote_laugh", type = "emote", label = "HAHA!", name = "HAHA! Emote", cost = 25, desc = "Playful belly-laugh grin." },
  { id = "emote_boom",  type = "emote", label = "BOOM!", name = "BOOM! Emote", cost = 30, desc = "Explosive combo blast." },
  { id = "emote_ez",    type = "emote", label = "EZ!",   name = "EZ! Emote",   cost = 30, desc = "360° flip clear taunt." },
  { id = "emote_cold",  type = "emote", label = "COLD!", name = "COLD! Emote", cost = 35, desc = "Frosty precision shiver." },
  { id = "emote_rip",   type = "emote", label = "RIP!",  name = "RIP! Emote",  cost = 40, desc = "Spectral skull collapse." },
  -- 8 Smooth Dual-Combined Adaptive UI Themes
  { id = "theme_plum",     type = "theme", name = "Navy & Brass",         cost = 0,  desc = "Classic slate-navy & aged brass.",   bg = { 0.11, 0.15, 0.25 }, hi = { 0.22, 0.29, 0.44 }, dark = { 0.05, 0.08, 0.14 }, accent = { 0.83, 0.65, 0.29 } },
  { id = "theme_obsidian", type = "theme", name = "Obsidian & Gold",      cost = 40, desc = "Velvet charcoal & molten gold.",     bg = { 0.09, 0.10, 0.14 }, hi = { 0.19, 0.20, 0.27 }, dark = { 0.04, 0.04, 0.07 }, accent = { 0.94, 0.71, 0.16 } },
  { id = "theme_frost",    type = "theme", name = "Glacier & Aurora",     cost = 55, desc = "Cool glacier slate & aurora cyan.",  bg = { 0.09, 0.19, 0.28 }, hi = { 0.16, 0.34, 0.46 }, dark = { 0.05, 0.10, 0.16 }, accent = { 0.22, 0.85, 0.96 } },
  { id = "theme_crimson",  type = "theme", name = "Crimson & Rose-Gold",  cost = 65, desc = "Deep wine-iron & forged rose-gold.", bg = { 0.23, 0.09, 0.14 }, hi = { 0.36, 0.16, 0.22 }, dark = { 0.12, 0.04, 0.07 }, accent = { 0.96, 0.64, 0.38 } },
  { id = "theme_emerald",  type = "theme", name = "Emerald & Jade",       cost = 65, desc = "Rich forest canopy & sunlit jade.",  bg = { 0.07, 0.20, 0.16 }, hi = { 0.13, 0.33, 0.26 }, dark = { 0.04, 0.11, 0.09 }, accent = { 0.32, 0.89, 0.64 } },
  { id = "theme_amethyst", type = "theme", name = "Amethyst & Astral",    cost = 75, desc = "Midnight plum & violet-sky sheen.",  bg = { 0.16, 0.09, 0.28 }, hi = { 0.28, 0.18, 0.45 }, dark = { 0.09, 0.04, 0.16 }, accent = { 0.75, 0.52, 0.99 } },
  { id = "theme_sunset",   type = "theme", name = "Dusk & Amber Sky",     cost = 80, desc = "Twilight indigo & warm coral-gold.", bg = { 0.17, 0.14, 0.30 }, hi = { 0.30, 0.22, 0.44 }, dark = { 0.09, 0.07, 0.17 }, accent = { 0.98, 0.57, 0.24 } },
  { id = "theme_ivory",    type = "theme", name = "Alabaster & Sapphire", cost = 85, desc = "Daylight ivory & royal sapphire.",   bg = { 0.88, 0.85, 0.77 }, hi = { 0.96, 0.94, 0.88 }, dark = { 0.48, 0.44, 0.36 }, accent = { 0.15, 0.39, 0.92 }, light = true },
}

M.FREE_EMOTES = { "emote_gg", "emote_charge", "emote_hold", "emote_nice" }

function M.find(id)
  for _, it in ipairs(M.ITEMS) do if it.id == id then return it end end
  return nil
end

function M.by_type(t)
  local out = {}
  for _, it in ipairs(M.ITEMS) do if it.type == t then out[#out + 1] = it end end
  return out
end

function M.get_theme(id)
  local th = M.find(id)
  if th and th.type == "theme" then return th end
  return M.find("theme_plum")
end

return M
