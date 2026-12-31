-- LongLast Data: Biomes(4), Commanders(6), Units(10), Evolutions(20), Enemies(8), Bosses(5)
local M = {}

-- Brief §9.4 Environmental Biomes with REAL combat effects
M.BIOMES = {
  ancient_forest = {
    id = "ancient_forest", name = "Ancient Forest",
    desc = "Allies regen 3 HP/s; Venom deals +25% DMG.",
    sky = { 0.62, 0.82, 0.93 }, ground = { 0.52, 0.66, 0.42 }, trim = { 0.31, 0.44, 0.26 },
    effect = "regen",
  },
  frozen_kingdom = {
    id = "frozen_kingdom", name = "Frozen Kingdom",
    desc = "Enemies start Chilled (-15% SPD); Frost hits slow harder.",
    sky = { 0.57, 0.72, 0.83 }, ground = { 0.73, 0.82, 0.88 }, trim = { 0.37, 0.47, 0.57 },
    effect = "chill",
  },
  volcanic_lands = {
    id = "volcanic_lands", name = "Volcanic Lands",
    desc = "Burning tiles flare every 6s; Fire hits deal +25% DMG.",
    sky = { 0.82, 0.62, 0.48 }, ground = { 0.64, 0.44, 0.33 }, trim = { 0.42, 0.24, 0.19 },
    effect = "burn_tiles",
  },
  void_realm = {
    id = "void_realm", name = "Void Realm",
    desc = "Every 7s Void pulses drain 3% HP & grant +8% DMG.",
    sky = { 0.14, 0.11, 0.20 }, ground = { 0.26, 0.22, 0.34 }, trim = { 0.15, 0.12, 0.21 },
    effect = "void_pulse",
  },
  sky_citadel = {
    id = "sky_citadel", name = "Sky Citadel",
    desc = "Tailwind: +10% Move SPD & +12% Crit on marble clouds.",
    sky = { 0.56, 0.78, 0.96 }, ground = { 0.90, 0.88, 0.80 }, trim = { 0.76, 0.64, 0.34 },
    effect = "tailwind",
  },
  sunken_sanctum = {
    id = "sunken_sanctum", name = "Sunken Sanctum",
    desc = "Tidal Mend: Allies regen 4 HP/s & Magic +15% DMG.",
    sky = { 0.36, 0.72, 0.76 }, ground = { 0.30, 0.54, 0.52 }, trim = { 0.18, 0.36, 0.34 },
    effect = "regen",
  },
  obsidian_caldera = {
    id = "obsidian_caldera", name = "Obsidian Caldera",
    desc = "Magma Forge: Lava surges & Fire deals +35% DMG.",
    sky = { 0.36, 0.16, 0.12 }, ground = { 0.22, 0.18, 0.18 }, trim = { 0.90, 0.38, 0.12 },
    effect = "burn_tiles",
  },
  starlight_nexus = {
    id = "starlight_nexus", name = "Starlight Nexus",
    desc = "Cosmic Surge: +25% Energy gain & astral crit arcs.",
    sky = { 0.12, 0.08, 0.24 }, ground = { 0.22, 0.20, 0.34 }, trim = { 0.72, 0.48, 0.96 },
    effect = "void_pulse",
  },
}

-- Brief §10.3 Six Balanced Commanders (each with real strength AND disadvantage!)
M.COMMANDERS = {
  warlord = {
    id = "warlord", name = "Warlord", title = "+Frontline HP/ATK · -1 Reroll",
    startingUnit = "vanguard", startingGold = 54, startingLives = 4, armyCapBase = 6,
    startingRerolls = 1, startingWildTokens = 1, spinCost = 20, colRerollCost = 14, lockCost = 4,
    startingRelics = { "whetstone" }, favoredFamily = "warrior",
    bonusDesc = "Starts with Whetstone & Vanguard. Fewer rerolls.",
  },
  scholar = {
    id = "scholar", name = "Scholar", title = "+Magic/Wild · Fragile Start",
    startingUnit = "arcanist", startingGold = 56, startingLives = 3, armyCapBase = 6,
    startingRerolls = 2, startingWildTokens = 2, spinCost = 20, colRerollCost = 12, lockCost = 4,
    startingRelics = { "ward_bell" }, favoredFamily = "mage",
    bonusDesc = "Starts with 2 Wild Tokens & Arcanist. -1 starting life.",
  },
  mechanic = {
    id = "mechanic", name = "Mechanic", title = "+Nudges/Cheap Locks · -ATK",
    startingUnit = "ironclad", startingGold = 52, startingLives = 3, armyCapBase = 6,
    startingRerolls = 3, startingWildTokens = 1, spinCost = 18, colRerollCost = 10, lockCost = 2,
    startingRelics = { "lucky_gear" }, favoredFamily = "guardian",
    bonusDesc = "Cheap 18g spins, 2g locks, Lucky Gear.",
  },
  beastmaster = {
    id = "beastmaster", name = "Beastmaster", title = "+Army Cap/Pack · -Gold",
    startingUnit = "warg", startingGold = 46, startingLives = 3, armyCapBase = 7,
    startingRerolls = 2, startingWildTokens = 1, spinCost = 20, colRerollCost = 12, lockCost = 4,
    startingRelics = { "ember_sigil" }, favoredFamily = "beast",
    bonusDesc = "+1 army cap & Warg Rider start. Lower starting gold.",
  },
  shadowcaller = {
    id = "shadowcaller", name = "Shadowcaller", title = "+Essence/Absorb · -1 Life",
    startingUnit = "alchemist", startingGold = 58, startingLives = 2, armyCapBase = 6,
    startingRerolls = 2, startingWildTokens = 1, spinCost = 20, colRerollCost = 12, lockCost = 4,
    startingRelics = { "lifeblood_vial" }, favoredFamily = "spirit",
    bonusDesc = "Starts with +2 Essence & Plaguewright. Only 2 lives!",
  },
  fortune_seeker = {
    id = "fortune_seeker", name = "Fortune Seeker", title = "+Rerolls/Gold · +10% Debt",
    startingUnit = "skirmisher", startingGold = 68, startingLives = 3, armyCapBase = 6,
    startingRerolls = 4, startingWildTokens = 1, spinCost = 22, colRerollCost = 10, lockCost = 4,
    startingRelics = { "golden_ledger" }, favoredFamily = "archer",
    bonusDesc = "68g & 4 rerolls! Begins with 10% Fate Debt.",
  },
}

M.COMMANDER_ORDER = { "warlord", "scholar", "mechanic", "beastmaster", "shadowcaller", "fortune_seeker" }

-- 10 Basic Units (plus 20 Evolution branches below!)
M.UNITS = {
  vanguard = {
    id = "vanguard", name = "Vanguard", rarity = "common", family = "warrior", role = "melee", preferredCol = 2,
    color = { 0.90, 0.42, 0.34 },
    stats = { maxHp = 215, attack = 22, magicPower = 0, attackSpeed = 0.95, armor = 14, resistance = 8, critChance = 0.08, critDamage = 1.6, range = 1.25, moveSpeed = 1.25 },
    ability = { id = "cleave", name = "Sun Cleave", energyCost = 100, desc = "Strikes target + adjacent foe for 145% ATK." },
    evolutions = { "bulwark_paladin", "rift_berserker" },
  },
  ironclad = {
    id = "ironclad", name = "Ironclad", rarity = "common", family = "guardian", role = "tank", preferredCol = 2,
    color = { 0.44, 0.68, 0.92 },
    stats = { maxHp = 315, attack = 15, magicPower = 0, attackSpeed = 0.78, armor = 28, resistance = 16, critChance = 0.05, critDamage = 1.5, range = 1.2, moveSpeed = 1.0 },
    ability = { id = "bulwark", name = "Iron Wall", energyCost = 100, desc = "Gains 85 Shield & taunts nearby enemies." },
    evolutions = { "aegis_sentinel", "thorn_bastion" },
  },
  skirmisher = {
    id = "skirmisher", name = "Skirmisher", rarity = "uncommon", family = "archer", role = "ranged", preferredCol = 0,
    color = { 0.38, 0.80, 0.46 },
    stats = { maxHp = 140, attack = 25, magicPower = 0, attackSpeed = 1.28, armor = 6, resistance = 8, critChance = 0.16, critDamage = 1.75, range = 3.9, moveSpeed = 1.3 },
    ability = { id = "volley", name = "Twin Shot", energyCost = 100, desc = "Fires 2 piercing arrows for 105% ATK." },
    evolutions = { "deadeye_ranger", "venom_stalker" },
  },
  arcanist = {
    id = "arcanist", name = "Arcanist", rarity = "uncommon", family = "mage", role = "mage", preferredCol = 0,
    color = { 0.72, 0.48, 0.94 },
    stats = { maxHp = 145, attack = 12, magicPower = 30, attackSpeed = 0.95, armor = 5, resistance = 20, critChance = 0.10, critDamage = 1.6, range = 4.2, moveSpeed = 1.1 },
    ability = { id = "ember_nova", name = "Arc Nova", energyCost = 100, desc = "Blasts up to 3 enemies for 125% MAG." },
    evolutions = { "pyro_savant", "frost_oracle" },
  },
  warg = {
    id = "warg", name = "Warg Rider", rarity = "common", family = "beast", role = "melee", preferredCol = 2,
    color = { 0.88, 0.62, 0.30 },
    stats = { maxHp = 190, attack = 24, magicPower = 0, attackSpeed = 1.35, armor = 10, resistance = 6, critChance = 0.18, critDamage = 1.8, range = 1.25, moveSpeed = 1.75 },
    ability = { id = "rend", name = "Savage Pounce", energyCost = 90, desc = "Bites for 155% ATK & restores 12% HP." },
    evolutions = { "alpha_fang", "iron_howler" },
  },
  wisp = {
    id = "wisp", name = "Ember Wisp", rarity = "uncommon", family = "spirit", role = "support", preferredCol = 0,
    color = { 0.34, 0.84, 0.88 },
    stats = { maxHp = 155, attack = 10, magicPower = 24, attackSpeed = 1.0, armor = 6, resistance = 24, critChance = 0.08, critDamage = 1.5, range = 3.8, moveSpeed = 1.2 },
    ability = { id = "mend", name = "Aether Mend", energyCost = 90, desc = "Heals lowest ally for 165% MAG & +25 Shield." },
    evolutions = { "sun_seraph", "void_lantern" },
  },
  sentinel = {
    id = "sentinel", name = "Runeguard", rarity = "rare", family = "guardian", role = "tank", preferredCol = 2,
    color = { 0.72, 0.78, 0.90 },
    stats = { maxHp = 340, attack = 20, magicPower = 12, attackSpeed = 0.82, armor = 32, resistance = 22, critChance = 0.06, critDamage = 1.5, range = 1.3, moveSpeed = 0.95 },
    ability = { id = "rune_pulse", name = "Rune Slam", energyCost = 100, desc = "Shocks nearby foes for 110% ATK & gains 70 Shield." },
    evolutions = { "bastion_titan", "spellbreaker" },
  },
  alchemist = {
    id = "alchemist", name = "Plaguewright", rarity = "rare", family = "spirit", role = "mage", preferredCol = 1,
    color = { 0.54, 0.88, 0.36 },
    stats = { maxHp = 160, attack = 13, magicPower = 28, attackSpeed = 1.05, armor = 8, resistance = 18, critChance = 0.12, critDamage = 1.6, range = 3.4, moveSpeed = 1.15 },
    ability = { id = "plague_flask", name = "Blight Flask", energyCost = 95, desc = "Poisons up to 3 foes for 3 stacks + 100% MAG." },
    evolutions = { "mire_apothecar", "ember_chemist" },
  },
  knight = {
    id = "knight", name = "Storm Knight", rarity = "epic", family = "warrior", role = "melee", preferredCol = 2,
    color = { 0.94, 0.82, 0.42 },
    stats = { maxHp = 265, attack = 29, magicPower = 12, attackSpeed = 1.08, armor = 20, resistance = 14, critChance = 0.15, critDamage = 1.85, range = 1.4, moveSpeed = 1.45 },
    ability = { id = "thunder_charge", name = "Tempest Lance", energyCost = 95, desc = "Charges line dealing 165% ATK." },
    evolutions = { "dragon_rider", "sky_champion" },
  },
  bombardier = {
    id = "bombardier", name = "Bombardier", rarity = "rare", family = "archer", role = "ranged", preferredCol = 0,
    color = { 0.94, 0.54, 0.28 },
    stats = { maxHp = 150, attack = 31, magicPower = 8, attackSpeed = 0.80, armor = 8, resistance = 8, critChance = 0.14, critDamage = 1.85, range = 4.1, moveSpeed = 1.05 },
    ability = { id = "shell", name = "Mortar Shell", energyCost = 100, desc = "AoE blast dealing 140% ATK to cluster." },
    evolutions = { "siege_master", "flare_gunner" },
  },
  sunblade = {
    id = "sunblade", name = "Sunblade Sovereign", rarity = "epic", family = "warrior", role = "melee", preferredCol = 2,
    color = { 0.98, 0.78, 0.24 },
    stats = { maxHp = 290, attack = 32, magicPower = 14, attackSpeed = 1.02, armor = 24, resistance = 16, critChance = 0.16, critDamage = 1.85, range = 1.35, moveSpeed = 1.35 },
    ability = { id = "solar_judgment", name = "Solar Judgment", energyCost = 95, desc = "Cleaves up to 3 foes for 165% ATK & gains 65 Shield." },
    evolutions = { "dawn_emperor", "solar_reaver" },
  },
}

M.UNIT_ORDER = {
  "vanguard", "ironclad", "skirmisher", "arcanist", "warg",
  "wisp", "sentinel", "alchemist", "knight", "bombardier", "sunblade",
}

-- 20 Distinct Branching Evolutions (2 per unit)
M.EVOLUTIONS = {
  bulwark_paladin = { id = "bulwark_paladin", baseId = "vanguard",   name = "Sun Paladin",    branch = "Defense / Heal",    color = { 0.96, 0.82, 0.36 }, bonus = { maxHp = 140, armor = 16, attack = 8 },                 ability = { id = "holy_ward", name = "Radiant Ward", energyCost = 95, desc = "Heals self + lowest ally 70 HP & 50 Shield." } },
  rift_berserker  = { id = "rift_berserker",  baseId = "vanguard",   name = "Rift Berserker", branch = "Crit / Speed",      color = { 0.94, 0.30, 0.30 }, bonus = { attack = 20, attackSpeed = 0.32, critChance = 0.18 },   ability = { id = "blood_spin", name = "Whirlwind", energyCost = 90, desc = "Hits all adjacent foes for 170% ATK." } },
  aegis_sentinel  = { id = "aegis_sentinel",  baseId = "ironclad",   name = "Aegis Warden",   branch = "Shield Fortress",   color = { 0.42, 0.86, 0.98 }, bonus = { maxHp = 190, armor = 22, resistance = 16 },           ability = { id = "aegis_dome", name = "Aegis Dome", energyCost = 100, desc = "Shields entire team for 55 HP." } },
  thorn_bastion   = { id = "thorn_bastion",   baseId = "ironclad",   name = "Thorn Bastion",  branch = "Reflect / Bruiser", color = { 0.34, 0.84, 0.62 }, bonus = { maxHp = 130, attack = 16, armor = 14 },               ability = { id = "thorn_nova", name = "Briar Burst", energyCost = 95, desc = "Poisons & hits nearby foes for 140% ATK." } },
  deadeye_ranger  = { id = "deadeye_ranger",  baseId = "skirmisher", name = "Deadeye",        branch = "Sniper / Crit",     color = { 0.48, 0.92, 0.54 }, bonus = { attack = 19, critChance = 0.22, critDamage = 0.45, range = 0.8 }, ability = { id = "snipe", name = "Piercing Shot", energyCost = 95, desc = "High-crit shot for 220% ATK." } },
  venom_stalker   = { id = "venom_stalker",   baseId = "skirmisher", name = "Venom Stalker",  branch = "Poison / Haste",    color = { 0.62, 0.92, 0.32 }, bonus = { attack = 12, attackSpeed = 0.36 },                    ability = { id = "toxic_volley", name = "Toxic Volley", energyCost = 90, desc = "3 arrows applying Poison stacks." } },
  pyro_savant     = { id = "pyro_savant",     baseId = "arcanist",   name = "Pyro Savant",    branch = "Burn / AoE",        color = { 0.96, 0.48, 0.22 }, bonus = { magicPower = 26, critChance = 0.12 },                 ability = { id = "meteor", name = "Cinder Storm", energyCost = 95, desc = "Ignites up to 4 foes for 145% MAG." } },
  frost_oracle    = { id = "frost_oracle",    baseId = "arcanist",   name = "Frost Oracle",   branch = "Chill / Control",   color = { 0.46, 0.86, 1.00 }, bonus = { magicPower = 18, resistance = 16, maxHp = 55 },       ability = { id = "blizzard", name = "Glacier Ring", energyCost = 90, desc = "Freezes/Chills 3 foes for 120% MAG." } },
  alpha_fang      = { id = "alpha_fang",      baseId = "warg",       name = "Alpha Fang",     branch = "Burst / Lifesteal", color = { 0.96, 0.56, 0.26 }, bonus = { attack = 22, attackSpeed = 0.28, lifesteal = 0.18 },  ability = { id = "frenzy", name = "Pack Frenzy", energyCost = 85, desc = "Strikes twice for 130% ATK + heals." } },
  iron_howler     = { id = "iron_howler",     baseId = "warg",       name = "Iron Howler",    branch = "Pack Aura / Tank",  color = { 0.72, 0.78, 0.86 }, bonus = { maxHp = 135, armor = 14, attack = 10 },               ability = { id = "war_howl", name = "Iron Howl", energyCost = 95, desc = "Grants team +40 Shield & +12% ATK." } },
  sun_seraph      = { id = "sun_seraph",      baseId = "wisp",       name = "Sun Seraph",     branch = "Team Heal",         color = { 0.98, 0.86, 0.40 }, bonus = { magicPower = 22, maxHp = 65 },                        ability = { id = "sanctuary", name = "Dawn Pulse", energyCost = 90, desc = "Heals entire team for 115% MAG." } },
  void_lantern    = { id = "void_lantern",    baseId = "wisp",       name = "Void Lantern",   branch = "Curse / Drain",     color = { 0.78, 0.42, 0.98 }, bonus = { magicPower = 28, critChance = 0.12 },                 ability = { id = "soul_drain", name = "Soul Siphon", energyCost = 90, desc = "Drains 2 foes for 140% MAG & heals self." } },
  bastion_titan   = { id = "bastion_titan",   baseId = "sentinel",   name = "Bastion Titan",  branch = "Colossus Tank",     color = { 0.80, 0.86, 0.96 }, bonus = { maxHp = 220, armor = 24, attack = 12 },               ability = { id = "quake", name = "Stone Quake", energyCost = 100, desc = "Slams 3 foes for 130% ATK + 80 Shield." } },
  spellbreaker    = { id = "spellbreaker",    baseId = "sentinel",   name = "Spellbreaker",   branch = "Anti-Mage",         color = { 0.48, 0.82, 0.96 }, bonus = { maxHp = 120, resistance = 30, attack = 18 },          ability = { id = "silence", name = "Null Wave", energyCost = 90, desc = "Hits foes & cuts their ATK/MAG." } },
  mire_apothecar  = { id = "mire_apothecar",  baseId = "alchemist",  name = "Mire Apothecary", branch = "Plague / Heal",    color = { 0.48, 0.92, 0.48 }, bonus = { magicPower = 22, maxHp = 70 },                        ability = { id = "miasma", name = "Miasma Bloom", energyCost = 90, desc = "Poisons 4 foes & heals allies 55 HP." } },
  ember_chemist   = { id = "ember_chemist",   baseId = "alchemist",  name = "Ember Chemist",  branch = "Volatile Burn",     color = { 0.96, 0.56, 0.24 }, bonus = { magicPower = 30, critChance = 0.14 },                 ability = { id = "blast_pot", name = "Fire Flask", energyCost = 90, desc = "Ignites 4 foes for 155% MAG." } },
  dragon_rider    = { id = "dragon_rider",    baseId = "knight",     name = "Dragon Rider",   branch = "Flame / Bruiser",   color = { 0.98, 0.44, 0.26 }, bonus = { maxHp = 160, attack = 22, armor = 14 },               ability = { id = "wyrm_breath", name = "Wyrm Breath", energyCost = 95, desc = "Burns line of foes for 185% ATK." } },
  sky_champion    = { id = "sky_champion",    baseId = "knight",     name = "Sky Champion",   branch = "Speed / Crit",      color = { 0.96, 0.86, 0.44 }, bonus = { attack = 26, attackSpeed = 0.28, critChance = 0.16 },   ability = { id = "sky_dive", name = "Sky Strike", energyCost = 90, desc = "Strikes backline foe for 210% ATK." } },
  siege_master    = { id = "siege_master",    baseId = "bombardier", name = "Siege Master",   branch = "Heavy AoE",         color = { 0.88, 0.44, 0.24 }, bonus = { attack = 24, maxHp = 60, range = 0.6 },               ability = { id = "barrage", name = "Iron Barrage", energyCost = 100, desc = "3 mortar shots across enemy lanes." } },
  flare_gunner    = { id = "flare_gunner",    baseId = "bombardier", name = "Flare Gunner",   branch = "Burn / Rapid",      color = { 0.98, 0.68, 0.28 }, bonus = { attack = 16, attackSpeed = 0.34, critChance = 0.14 },   ability = { id = "flare", name = "Flare Burst", energyCost = 85, desc = "Ignites 3 foes & speeds up nearby ally." } },
  dawn_emperor    = { id = "dawn_emperor",    baseId = "sunblade",   name = "Dawn Emperor",   branch = "Shield / Command",  color = { 1.00, 0.88, 0.36 }, bonus = { maxHp = 185, armor = 20, attack = 14 },               ability = { id = "dawn_aegis", name = "Dawn Aegis", energyCost = 95, desc = "Shields team 65 HP & cleaves nearby foes." } },
  solar_reaver    = { id = "solar_reaver",    baseId = "sunblade",   name = "Solar Reaver",   branch = "Sunfire / Crit",    color = { 0.98, 0.48, 0.18 }, bonus = { attack = 28, attackSpeed = 0.26, critChance = 0.18 },   ability = { id = "solar_cleave", name = "Solar Cleave", energyCost = 90, desc = "Ignites & strikes up to 3 foes for 190% ATK." } },
}

-- Brief §7.1 All 8 Classic Enemy Archetypes + 8 New Villains (New Villains have -59% power: x0.41!)
M.ENEMIES = {
  -- Classic 8 Villains (preserved verbatim)
  swarmer      = { id = "swarmer",      name = "Ash Crawler",    archetype = "swarmer",      color = { 0.82, 0.30, 0.26 }, stats = { maxHp = 90,  attack = 11, magicPower = 0,  attackSpeed = 1.25, armor = 4,  resistance = 4,  range = 1.15, moveSpeed = 1.65 } },
  shieldbearer = { id = "shieldbearer", name = "Obsidian Guard", archetype = "shieldbearer", color = { 0.50, 0.54, 0.68 }, stats = { maxHp = 235, attack = 16, magicPower = 0,  attackSpeed = 0.72, armor = 26, resistance = 14, range = 1.20, moveSpeed = 0.85 } },
  archer       = { id = "archer",       name = "Cinder Bolt",    archetype = "archer",       color = { 0.92, 0.56, 0.26 }, stats = { maxHp = 110, attack = 19, magicPower = 0,  attackSpeed = 0.95, armor = 5,  resistance = 6,  range = 3.80, moveSpeed = 1.10 } },
  assassin     = { id = "assassin",     name = "Shade Blade",    archetype = "assassin",     color = { 0.66, 0.32, 0.82 }, stats = { maxHp = 115, attack = 24, magicPower = 0,  attackSpeed = 1.38, armor = 4,  resistance = 8,  range = 1.20, moveSpeed = 1.85 } },
  healer       = { id = "healer",       name = "Ember Mender",   archetype = "healer",       color = { 0.38, 0.82, 0.48 }, stats = { maxHp = 125, attack = 8,  magicPower = 20, attackSpeed = 0.85, armor = 6,  resistance = 16, range = 3.60, moveSpeed = 1.00 } },
  summoner     = { id = "summoner",     name = "Rift Caller",    archetype = "summoner",     color = { 0.34, 0.78, 0.94 }, stats = { maxHp = 135, attack = 10, magicPower = 18, attackSpeed = 0.78, armor = 6,  resistance = 18, range = 3.90, moveSpeed = 0.90 } },
  disruptor    = { id = "disruptor",    name = "Null Hexer",     archetype = "disruptor",    color = { 0.88, 0.32, 0.62 }, stats = { maxHp = 140, attack = 14, magicPower = 20, attackSpeed = 0.88, armor = 8,  resistance = 20, range = 3.70, moveSpeed = 1.00 } },
  mimic        = { id = "mimic",        name = "Shard Mimic",    archetype = "mimic",        color = { 0.82, 0.78, 0.36 }, stats = { maxHp = 170, attack = 18, magicPower = 12, attackSpeed = 1.05, armor = 14, resistance = 14, range = 2.10, moveSpeed = 1.25 } },
  -- New 8 Villains (-59% power = x0.41 HP/ATK/MAG/ARM/RES, paired with unique HD sprites!)
  goblin_raider = { id = "goblin_raider", name = "Cinder Imp",    archetype = "swarmer",      isNew = true, color = { 0.92, 0.38, 0.22 }, stats = { maxHp = 37, attack = 5,  magicPower = 0, attackSpeed = 1.25, armor = 2,  resistance = 2, range = 1.15, moveSpeed = 1.70 } },
  bone_crossbow = { id = "bone_crossbow", name = "Bone Crossbow", archetype = "archer",       isNew = true, color = { 0.98, 0.56, 0.24 }, stats = { maxHp = 45, attack = 8,  magicPower = 0, attackSpeed = 0.95, armor = 2,  resistance = 2, range = 3.80, moveSpeed = 1.12 } },
  dusk_stalker  = { id = "dusk_stalker",  name = "Dusk Stalker",  archetype = "assassin",     isNew = true, color = { 0.72, 0.38, 0.90 }, stats = { maxHp = 47, attack = 10, magicPower = 0, attackSpeed = 1.38, armor = 2,  resistance = 3, range = 1.20, moveSpeed = 1.90 } },
  plague_mender = { id = "plague_mender", name = "Plague Mender", archetype = "healer",       isNew = true, color = { 0.42, 0.86, 0.52 }, stats = { maxHp = 51, attack = 3,  magicPower = 8, attackSpeed = 0.85, armor = 2,  resistance = 7, range = 3.60, moveSpeed = 1.00 } },
  void_caller   = { id = "void_caller",   name = "Void Caller",   archetype = "summoner",     isNew = true, color = { 0.28, 0.82, 0.96 }, stats = { maxHp = 55, attack = 4,  magicPower = 7, attackSpeed = 0.78, armor = 2,  resistance = 7, range = 3.90, moveSpeed = 0.92 } },
  hex_acolyte   = { id = "hex_acolyte",   name = "Hex Acolyte",   archetype = "disruptor",    isNew = true, color = { 0.92, 0.34, 0.64 }, stats = { maxHp = 57, attack = 6,  magicPower = 8, attackSpeed = 0.88, armor = 3,  resistance = 8, range = 3.70, moveSpeed = 1.00 } },
  chest_mimic   = { id = "chest_mimic",   name = "Chest Mimic",   archetype = "mimic",        isNew = true, color = { 0.94, 0.76, 0.28 }, stats = { maxHp = 70, attack = 7,  magicPower = 5, attackSpeed = 1.05, armor = 6,  resistance = 6, range = 1.95, moveSpeed = 1.25 } },
  magma_brute   = { id = "magma_brute",   name = "Magma Brute",   archetype = "shieldbearer", isNew = true, color = { 0.98, 0.44, 0.14 }, stats = { maxHp = 96, attack = 7,  magicPower = 0, attackSpeed = 0.74, armor = 11, resistance = 6, range = 1.30, moveSpeed = 0.88 } },
}

M.ENEMY_ORDER = {
  "swarmer", "shieldbearer", "archer", "assassin", "healer", "summoner", "disruptor", "mimic",
  "goblin_raider", "bone_crossbow", "dusk_stalker", "plague_mender", "void_caller", "hex_acolyte", "chest_mimic", "magma_brute",
}

-- Brief §7.2 All 5 Classic Bosses + New Cinder Colossus (-59% power!)
M.BOSSES = {
  gatebreaker = {
    id = "gatebreaker", name = "THE GATEBREAKER", title = "Colossus of the Iron Wall",
    color = { 0.90, 0.30, 0.28 },
    stats = { maxHp = 980, attack = 34, magicPower = 18, attackSpeed = 0.78, armor = 22, resistance = 14, range = 1.5, moveSpeed = 0.85 },
    desc = "Telegraphs heavy lane slams that knock frontline units back.",
    mechanic = "slam_knockback",
  },
  reel_eater = {
    id = "reel_eater", name = "THE REEL EATER", title = "Devourer of Odds",
    color = { 0.76, 0.34, 0.96 },
    stats = { maxHp = 1120, attack = 32, magicPower = 28, attackSpeed = 0.88, armor = 18, resistance = 24, range = 3.4, moveSpeed = 0.90 },
    desc = "Corrupts an unlocked reel symbol into Ash Slag mid-battle!",
    mechanic = "corrupt_reel",
  },
  ash_colossus = {
    id = "ash_colossus", name = "THE ASH COLOSSUS", title = "Warden of Cinder",
    color = { 0.96, 0.50, 0.22 },
    stats = { maxHp = 1040, attack = 35, magicPower = 24, attackSpeed = 0.80, armor = 20, resistance = 16, range = 1.8, moveSpeed = 0.85 },
    desc = "Ignites battlefield rows with burning lava tiles.",
    mechanic = "burn_row",
  },
  mirror_queen = {
    id = "mirror_queen", name = "THE MIRROR QUEEN", title = "Sovereign of Glass",
    color = { 0.48, 0.86, 0.98 },
    stats = { maxHp = 960, attack = 28, magicPower = 30, attackSpeed = 0.92, armor = 16, resistance = 26, range = 3.6, moveSpeed = 0.95 },
    desc = "Summons a fragile shadow clone of your strongest unit!",
    mechanic = "clone_ally",
  },
  time_warden = {
    id = "time_warden", name = "THE TIME WARDEN", title = "Keeper of Stolen Seconds",
    color = { 0.96, 0.82, 0.36 },
    stats = { maxHp = 1080, attack = 30, magicPower = 26, attackSpeed = 1.00, armor = 20, resistance = 22, range = 3.2, moveSpeed = 0.95 },
    desc = "Slows allied attack speed & temporarily locks abilities.",
    mechanic = "time_slow",
  },
  cinder_colossus = {
    id = "cinder_colossus", name = "THE CINDER COLOSSUS", title = "Molten Magma Titan",
    isNew = true,
    color = { 0.98, 0.44, 0.14 },
    stats = { maxHp = 426, attack = 14, magicPower = 10, attackSpeed = 0.80, armor = 8, resistance = 7, range = 1.8, moveSpeed = 0.88 },
    desc = "New magma golem variant (-59% power). Scorches battlefield rows.",
    mechanic = "burn_row",
  },
}

M.BOSS_ORDER = { "gatebreaker", "reel_eater", "ash_colossus", "mirror_queen", "time_warden", "cinder_colossus" }

return M
