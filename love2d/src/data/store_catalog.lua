-- LongLast LÖVE2D — Store Catalog (8 Heroes, 6 Paid Emotes, 8 Dual-Color Adaptive Themes)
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
  { id = "hero_sunblade",    type = "character", sprite = "sunblade",       unitId = "sunblade",   name = "Sunblade Sovereign", cost = 95, desc = "Golden-plumed knight with solar broadsword." },
  -- 6 Purchasable Swords (Earned Embers — real combat stats + blade glow!)
  { id = "sword_iron",   type = "sword", name = "Knight's Broadsword",   cost = 0,  atk = 5,  mag = 0,  spd = 0,    crit = 0,    burn = 0,    color = { 0.80, 0.84, 0.88 }, desc = "+5 ATK · Reliable starter steel blade." },
  { id = "sword_ember",  type = "sword", name = "Emberbrand Greatsword", cost = 45, atk = 12, mag = 4,  spd = 0,    crit = 0.04, burn = 0.12, color = { 0.98, 0.57, 0.24 }, desc = "+12 ATK · +12% Burn · Roaring furnace." },
  { id = "sword_frost",  type = "sword", name = "Frostbite Claymore",    cost = 55, atk = 10, mag = 6,  spd = 0,    crit = 0.10, burn = 0,    color = { 0.22, 0.74, 0.97 }, desc = "+10 ATK · +10% Crit · Glacial edge." },
  { id = "sword_venom",  type = "sword", name = "Viperfang Blade",       cost = 65, atk = 14, mag = 0,  spd = 0.08, crit = 0.06, burn = 0,    color = { 0.29, 0.87, 0.50 }, desc = "+14 ATK · +8% SPD · Venom curve." },
  { id = "sword_storm",  type = "sword", name = "Stormcaller Katana",    cost = 80, atk = 16, mag = 6,  spd = 0.12, crit = 0.08, burn = 0,    color = { 0.99, 0.88, 0.28 }, desc = "+16 ATK · +12% SPD · Sky-forged." },
  { id = "sword_astral", type = "sword", name = "Starlight Greatsword",  cost = 95, atk = 22, mag = 12, spd = 0.06, crit = 0.15, burn = 0,    color = { 0.75, 0.52, 0.99 }, desc = "+22 ATK · +12 MAG · +15% Crit." },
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

function M.get_sword(id)
  local sw = M.find(id)
  if sw and sw.type == "sword" then return sw end
  return M.find("sword_iron")
end

-- Real-money Currency Packs (Billing Adapter ready; simulated in offline APK builds)
M.PACKS = {
  { id = "pack_emb_s",  name = "Spark Pouch",      price = "$0.99", embers = 150,  gems = 0,  coins = 0,  color = { 0.96, 0.62, 0.04 }, desc = "150 Embers for heroes & perks." },
  { id = "pack_emb_m",  name = "Blaze Chest",      price = "$2.99", embers = 550,  gems = 0,  coins = 0,  color = { 0.98, 0.57, 0.24 }, desc = "550 Embers (+100 bonus)." },
  { id = "pack_emb_l",  name = "Inferno Vault",    price = "$9.99", embers = 2200, gems = 0,  coins = 0,  color = { 0.98, 0.45, 0.09 }, desc = "2,200 Embers (+700 bonus)." },
  { id = "pack_gem_s",  name = "Gem Satchel",      price = "$0.99", embers = 0,    gems = 8,  coins = 0,  color = { 0.22, 0.74, 0.97 }, desc = "8 Astral Gems (Evo/Vault)." },
  { id = "pack_gem_l",  name = "Starlight Coffer", price = "$4.99", embers = 0,    gems = 50, coins = 0,  color = { 0.05, 0.65, 0.91 }, desc = "50 Astral Gems (+25% bonus)." },
  { id = "pack_coin_s", name = "Valor Purse",      price = "$0.99", embers = 0,    gems = 0,  coins = 12, color = { 0.99, 0.88, 0.28 }, desc = "12 Valor Coins (Heal/Tonic)." },
  { id = "pack_coin_l", name = "Warlord Treasury", price = "$4.99", embers = 0,    gems = 0,  coins = 75, color = { 0.92, 0.70, 0.03 }, desc = "75 Valor Coins (+25% bonus)." },
  { id = "pack_royal",  name = "Royal Forge Box",  price = "$6.99", embers = 900,  gems = 25, coins = 35, color = { 0.75, 0.52, 0.99 }, desc = "900 Emb + 25 Gems + 35 Coins." },
}

function M.find_pack(id)
  for _, p in ipairs(M.PACKS) do if p.id == id then return p end end
  return nil
end

return M
