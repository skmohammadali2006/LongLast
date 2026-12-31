-- LongLast Data: Symbols, Paylines, Cores(10), Relics(12), Equipment(10), Traits(6), Imprints(8), Elements(3)
local M = {}

-- 8 paylines across 1-indexed 3x3 grid:
-- [1] [2] [3]
-- [4] [5] [6]
-- [7] [8] [9]
M.PAYLINES = {
  { id = "row1", label = "Top Row",     cells = { 1, 2, 3 } },
  { id = "row2", label = "Mid Row",     cells = { 4, 5, 6 } },
  { id = "row3", label = "Bot Row",     cells = { 7, 8, 9 } },
  { id = "col1", label = "Left Col",    cells = { 1, 4, 7 } },
  { id = "col2", label = "Mid Col",     cells = { 2, 5, 8 } },
  { id = "col3", label = "Right Col",   cells = { 3, 6, 9 } },
  { id = "diag1", label = "Diag \\",    cells = { 1, 5, 9 } },
  { id = "diag2", label = "Diag /",     cells = { 3, 5, 7 } },
}

M.SYMBOLS = {
  vanguard   = { id = "vanguard",   name = "Vanguard",     category = "unit",     unitId = "vanguard",   weight = 16, overclockBonus = 1,  color = { 0.92, 0.42, 0.35 } },
  ironclad   = { id = "ironclad",   name = "Ironclad",     category = "unit",     unitId = "ironclad",   weight = 14, overclockBonus = 2,  color = { 0.42, 0.66, 0.92 } },
  skirmisher = { id = "skirmisher", name = "Skirmisher",   category = "unit",     unitId = "skirmisher", weight = 14, overclockBonus = 2,  color = { 0.38, 0.80, 0.46 } },
  arcanist   = { id = "arcanist",   name = "Arcanist",     category = "unit",     unitId = "arcanist",   weight = 12, overclockBonus = 3,  color = { 0.72, 0.48, 0.92 } },
  warg       = { id = "warg",       name = "Warg Rider",   category = "unit",     unitId = "warg",       weight = 11, overclockBonus = 2,  color = { 0.88, 0.62, 0.32 } },
  wisp       = { id = "wisp",       name = "Ember Wisp",   category = "unit",     unitId = "wisp",       weight = 10, overclockBonus = 2,  color = { 0.34, 0.84, 0.86 } },
  sentinel   = { id = "sentinel",   name = "Runeguard",    category = "unit",     unitId = "sentinel",   weight = 8,  overclockBonus = 3,  color = { 0.72, 0.78, 0.88 } },
  alchemist  = { id = "alchemist",  name = "Plaguewright", category = "unit",     unitId = "alchemist",  weight = 7,  overclockBonus = 3,  color = { 0.56, 0.88, 0.36 } },
  sunblade   = { id = "sunblade",   name = "Sunblade",     category = "unit",     unitId = "sunblade",   weight = 6,  overclockBonus = 4,  color = { 0.98, 0.78, 0.24 } },
  treasure   = { id = "treasure",   name = "Coin Vault",   category = "treasure", unitId = nil,          weight = 10, overclockBonus = 2,  color = { 0.96, 0.80, 0.28 } },
  slag       = { id = "slag",       name = "Ash Slag",     category = "hazard",   unitId = nil,          weight = 9,  overclockBonus = -2, color = { 0.40, 0.36, 0.42 } },
  curse      = { id = "curse",      name = "Rift Curse",   category = "curse",    unitId = nil,          weight = 3,  overclockBonus = 1,  color = { 0.82, 0.22, 0.46 } },
  wild       = { id = "wild",       name = "Aether Wild",  category = "wild",     unitId = nil,          weight = 6,  overclockBonus = 4,  color = { 0.36, 0.86, 0.98 } },
}

M.SYMBOL_ORDER = {
  "vanguard", "ironclad", "skirmisher", "arcanist", "warg", "wisp",
  "sentinel", "alchemist", "sunblade", "treasure", "slag", "curse", "wild",
}

M.CORES = {
  echo_core     = { id = "echo_core",     name = "Echo Core",     rarity = "rare",      color = { 0.38, 0.82, 0.96 }, desc = "3-match summons grant +1 shard & 35% chance to echo summon." },
  forge_core    = { id = "forge_core",    name = "Forge Core",    rarity = "uncommon",  color = { 0.96, 0.64, 0.28 }, desc = "Duplicate matches +16g; Absorb grants +25% bonus stats." },
  blood_core    = { id = "blood_core",    name = "Blood Core",    rarity = "rare",      color = { 0.90, 0.28, 0.32 }, desc = "Allies deal +28% damage but lose 8% max HP at combat start." },
  mirror_core   = { id = "mirror_core",   name = "Mirror Core",   rarity = "rare",      color = { 0.72, 0.86, 1.00 }, desc = "Center reel has 28% chance to mirror an edge symbol after spin." },
  nature_core   = { id = "nature_core",   name = "Nature Core",   rarity = "uncommon",  color = { 0.38, 0.82, 0.44 }, desc = "Allies heal 12 HP every 3s; Wisp/Alchemist +20% MAG." },
  chrono_core   = { id = "chrono_core",   name = "Chrono Core",   rarity = "rare",      color = { 0.94, 0.82, 0.44 }, desc = "+1 free Column Reroll after every cleared wave." },
  chaos_core    = { id = "chaos_core",    name = "Chaos Core",    rarity = "epic",      color = { 0.82, 0.42, 0.96 }, desc = "20% chance per spin to forge +1 Wild Token; +10% Crit DMG." },
  dominion_core = { id = "dominion_core", name = "Dominion Core", rarity = "rare",      color = { 0.96, 0.78, 0.28 }, desc = "Boosts matching odds of your commander's favored unit family." },
  pack_core     = { id = "pack_core",     name = "Pack Core",     rarity = "uncommon",  color = { 0.86, 0.56, 0.30 }, desc = "Every 3-match yields +12g; Beasts/Warriors gain +10% SPD." },
  spark_core    = { id = "spark_core",    name = "Spark Core",    rarity = "epic",      color = { 0.98, 0.88, 0.32 }, desc = "Critical hits trigger chain lightning for 35% ATK splash." },
}

M.RELICS = {
  whetstone      = { id = "whetstone",      name = "Whetstone",       rarity = "common",   color = { 0.86, 0.84, 0.80 }, desc = "All allies gain +6 Attack." },
  iron_plate     = { id = "iron_plate",     name = "Iron Plate",      rarity = "common",   color = { 0.62, 0.72, 0.82 }, desc = "All allies gain +8 Armor." },
  ember_sigil    = { id = "ember_sigil",    name = "Ember Sigil",     rarity = "uncommon", color = { 0.96, 0.48, 0.24 }, desc = "All allies gain +8% Crit Chance." },
  lucky_gear     = { id = "lucky_gear",     name = "Lucky Gear",      rarity = "uncommon", color = { 0.96, 0.84, 0.32 }, desc = "Wild +4 weight; Ash Slag -3 weight on reels." },
  lifeblood_vial = { id = "lifeblood_vial", name = "Lifeblood Vial",  rarity = "common",   color = { 0.92, 0.36, 0.46 }, desc = "All allies +30 Max HP & heal +20% after waves." },
  brass_clock    = { id = "brass_clock",    name = "Brass Clock",     rarity = "uncommon", color = { 0.84, 0.70, 0.36 }, desc = "+1 Reroll now and every 2 cleared waves." },
  debt_seal      = { id = "debt_seal",      name = "Debt Seal",       rarity = "rare",     color = { 0.66, 0.50, 0.88 }, desc = "Reduces enemy scaling from Fate Debt & Overclock by 45%." },
  golden_ledger  = { id = "golden_ledger",  name = "Golden Ledger",   rarity = "uncommon", color = { 0.96, 0.82, 0.28 }, desc = "Near-miss spins award +5 extra gold." },
  ward_bell      = { id = "ward_bell",      name = "Ward Bell",       rarity = "uncommon", color = { 0.48, 0.82, 0.92 }, desc = "All allies begin combat with a 40 HP Shield." },
  thorn_crown    = { id = "thorn_crown",    name = "Thorn Crown",     rarity = "rare",     color = { 0.44, 0.80, 0.56 }, desc = "Frontline reflects 18% of melee damage taken." },
  eagle_lens     = { id = "eagle_lens",     name = "Eagle Lens",      rarity = "uncommon", color = { 0.52, 0.92, 0.62 }, desc = "Ranged allies gain +0.6 Range & +10% Crit DMG." },
  nudge_cog      = { id = "nudge_cog",      name = "Nudge Cog",       rarity = "uncommon", color = { 0.78, 0.78, 0.84 }, desc = "Gain +1 Nudge charge after every cleared wave." },
}

M.EQUIPMENT = {
  flame_blade     = { id = "flame_blade",     name = "Flame Sword",     rarity = "uncommon", color = { 0.96, 0.48, 0.22 }, stats = { attack = 9 },                         effect = "burn",       desc = "+9 ATK. Attacks ignite targets (Burn)." },
  guardian_shield = { id = "guardian_shield", name = "Guardian Shield", rarity = "common",   color = { 0.52, 0.74, 0.94 }, stats = { maxHp = 65, armor = 12 },             effect = "shield_wall", desc = "+65 HP, +12 ARM. Reduces incoming DMG." },
  phantom_cloak   = { id = "phantom_cloak",   name = "Phantom Cloak",   rarity = "rare",     color = { 0.62, 0.56, 0.88 }, stats = { dodge = 0.16, attackSpeed = 0.10 },   effect = "dodge",      desc = "+16% Dodge, +0.10 SPD." },
  berserker_ring  = { id = "berserker_ring",  name = "Berserker Ring",  rarity = "rare",     color = { 0.92, 0.30, 0.30 }, stats = { attack = 8, critChance = 0.12 },      effect = "low_hp_rage", desc = "+8 ATK, +12% Crit. +35% DMG under 50% HP." },
  mana_crystal    = { id = "mana_crystal",    name = "Mana Crystal",    rarity = "uncommon", color = { 0.38, 0.82, 0.98 }, stats = { magicPower = 14, energyGain = 0.35 }, effect = "fast_cast",  desc = "+14 MAG, +35% Energy gain." },
  hunters_mark    = { id = "hunters_mark",    name = "Hunter's Mark",   rarity = "rare",     color = { 0.96, 0.80, 0.26 }, stats = { critChance = 0.10, critDamage = 0.30 }, effect = "boss_slayer", desc = "+10% Crit, +30% Crit DMG vs Bosses." },
  vampiric_fang   = { id = "vampiric_fang",   name = "Vampiric Fang",   rarity = "rare",     color = { 0.88, 0.26, 0.42 }, stats = { attack = 7, lifesteal = 0.18 },       effect = "lifesteal",  desc = "+7 ATK, 18% Lifesteal." },
  stormfeather    = { id = "stormfeather",    name = "Stormfeather",    rarity = "uncommon", color = { 0.48, 0.92, 0.88 }, stats = { attackSpeed = 0.26, moveSpeed = 0.3 }, effect = "haste",      desc = "+0.26 SPD, faster movement." },
  venom_vial      = { id = "venom_vial",      name = "Venom Vial",      rarity = "uncommon", color = { 0.56, 0.90, 0.34 }, stats = { attack = 5 },                         effect = "poison",     desc = "+5 ATK. Attacks stack Poison." },
  aegis_charm     = { id = "aegis_charm",     name = "Aegis Charm",     rarity = "common",   color = { 0.88, 0.82, 0.62 }, stats = { resistance = 16, maxHp = 35 },        effect = "ward",       desc = "+35 HP, +16 RES." },
}

-- Brief §6.4 Personality Traits (all mechanically active!)
M.TRAITS = {
  { id = "greedy",       name = "Greedy",       color = { 0.96, 0.80, 0.28 }, desc = "+1% ATK per 12g held (max +25%)." },
  { id = "loyal",        name = "Loyal",        color = { 0.46, 0.78, 0.96 }, desc = "+14% ATK & ARM when adjacent to an ally." },
  { id = "bloodthirsty", name = "Bloodthirsty", color = { 0.92, 0.32, 0.34 }, desc = "+10% ATK after each enemy defeated (max +40%)." },
  { id = "cowardly",     name = "Cowardly",     color = { 0.84, 0.82, 0.56 }, desc = "Gains +50% SPD & retreats briefly below 35% HP." },
  { id = "protective",   name = "Protective",   color = { 0.44, 0.86, 0.62 }, desc = "Grants nearest injured ally +20 shield on cast." },
  { id = "unstable",     name = "Unstable",     color = { 0.82, 0.46, 0.96 }, desc = "Every 4s swings ATK randomly between -15% and +35%." },
}

M.ELEMENTS = {
  { id = "fire",  name = "Fire",  color = { 0.96, 0.46, 0.22 }, desc = "Attacks inflict Burn (6 DMG/s)." },
  { id = "frost", name = "Frost", color = { 0.44, 0.84, 0.98 }, desc = "Attacks Chill enemies (-28% SPD)." },
  { id = "venom", name = "Venom", color = { 0.56, 0.90, 0.34 }, desc = "Attacks stack Poison (4 DMG/s/stack)." },
}

M.IMPRINTS = {
  { id = "swift_edge",    name = "Swift Edge",    rarity = "common",    weight = 22, color = { 0.76, 0.86, 0.96 }, stats = { attackSpeed = 0.14 },            desc = "+0.14 Attack Speed." },
  { id = "iron_skin",     name = "Iron Skin",     rarity = "common",    weight = 22, color = { 0.74, 0.78, 0.84 }, stats = { armor = 10, maxHp = 28 },        desc = "+10 ARM, +28 HP." },
  { id = "sharp_focus",   name = "Sharp Focus",   rarity = "uncommon",  weight = 16, color = { 0.44, 0.88, 0.54 }, stats = { critChance = 0.09 },             desc = "+9% Crit Chance." },
  { id = "arcane_spark",  name = "Arcane Spark",  rarity = "uncommon",  weight = 16, color = { 0.72, 0.52, 0.96 }, stats = { magicPower = 12 },               desc = "+12 Magic Power." },
  { id = "siphon_soul",   name = "Siphon Soul",   rarity = "rare",      weight = 10, color = { 0.92, 0.38, 0.48 }, stats = { lifesteal = 0.12 },              desc = "12% Lifesteal." },
  { id = "titans_grip",   name = "Titan's Grip",  rarity = "rare",      weight = 10, color = { 0.96, 0.72, 0.28 }, stats = { attack = 12, maxHp = 35 },       desc = "+12 ATK, +35 HP." },
  { id = "phase_step",    name = "Phase Step",    rarity = "epic",      weight = 5,  color = { 0.48, 0.92, 0.98 }, stats = { dodge = 0.14, attackSpeed = 0.12 }, desc = "+14% Dodge, +0.12 SPD." },
  { id = "fated_crown",   name = "Fated Crown",   rarity = "legendary", weight = 2,  color = { 0.98, 0.88, 0.34 }, stats = { attack = 15, critDamage = 0.35, maxHp = 45 }, desc = "+15 ATK, +35% Crit DMG, +45 HP." },
}

return M
