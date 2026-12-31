-- LongLast Data: Waves(12), Bonds(6), Destiny(6), Debt Pacts(4), Rivals(5), Map Nodes(8), Synergies(20), Achievements(10)
local M = {}

M.WAVES = {
  { wave = 1,  name = "First Spark",       biome = "ancient_forest", scale = 0.70, earlyArenaNerf = true, goldReward = 34, rerollReward = 1, spawns = {
    { id = "swarmer", row = 0, col = 3.45 }, { id = "swarmer", row = 1, col = 3.98 }, { id = "swarmer", row = 2, col = 3.35 },
  }},
  { wave = 2,  name = "Forest Prowlers",   biome = "ancient_forest", scale = 0.85, earlyArenaNerf = true, goldReward = 40, rerollReward = 1, spawns = {
    { id = "swarmer", row = 0, col = 3.45 }, { id = "shieldbearer", row = 1, col = 3.95 }, { id = "archer", row = 2, col = 3.98 }, { id = "swarmer", row = 1, col = 3.05 },
  }},
  { wave = 3,  name = "Gatebreaker Vanguard", biome = "ancient_forest", scale = 1.06, earlyArenaNerf = true, goldReward = 55, rerollReward = 1, isJudgment = true, isBoss = true, spawns = {
    { id = "gatebreaker", row = 1, col = 3.92, isBoss = true }, { id = "swarmer", row = 0, col = 3.25 }, { id = "archer", row = 2, col = 3.35 },
  }},
  { wave = 4,  name = "Hollow Outpost",    biome = "void_realm",     scale = 2.22, goldReward = 44, rerollReward = 1, spawns = {
    { id = "shieldbearer", row = 0, col = 3.55 }, { id = "shieldbearer", row = 2, col = 3.50 }, { id = "healer", row = 1, col = 3.98 }, { id = "archer", row = 0, col = 3.02 },
  }},
  { wave = 5,  name = "Shadow Skirmish",   biome = "void_realm",     scale = 2.55, goldReward = 48, rerollReward = 1, spawns = {
    { id = "assassin", row = 0, col = 3.50 }, { id = "assassin", row = 2, col = 3.55 }, { id = "disruptor", row = 1, col = 3.98 }, { id = "swarmer", row = 1, col = 3.05 },
  }},
  { wave = 6,  name = "Mirror Sovereign",  biome = "void_realm",     scale = 2.85, goldReward = 68, rerollReward = 2, isBoss = true, spawns = {
    { id = "mirror_queen", row = 1, col = 3.92, isBoss = true }, { id = "healer", row = 0, col = 3.25 }, { id = "shieldbearer", row = 2, col = 3.35 },
  }},
  { wave = 7,  name = "Cinder Rift",       biome = "volcanic_lands", scale = 3.18, goldReward = 52, rerollReward = 1, spawns = {
    { id = "summoner", row = 0, col = 3.60 }, { id = "mimic", row = 1, col = 3.98 }, { id = "archer", row = 2, col = 3.55 }, { id = "shieldbearer", row = 1, col = 3.05 },
  }},
  { wave = 8,  name = "Scorch Legion",     biome = "volcanic_lands", scale = 3.55, goldReward = 56, rerollReward = 1, spawns = {
    { id = "assassin", row = 0, col = 3.60 }, { id = "disruptor", row = 2, col = 3.65 }, { id = "healer", row = 1, col = 3.98 }, { id = "shieldbearer", row = 0, col = 3.05 }, { id = "swarmer", row = 2, col = 3.05 },
  }},
  { wave = 9,  name = "Ash Colossus",      biome = "volcanic_lands", scale = 3.95, goldReward = 78, rerollReward = 2, isBoss = true, spawns = {
    { id = "ash_colossus", row = 1, col = 3.92, isBoss = true }, { id = "summoner", row = 0, col = 3.25 }, { id = "archer", row = 2, col = 3.35 },
  }},
  { wave = 10, name = "Frostveil Spire",   biome = "frozen_kingdom", scale = 4.30, goldReward = 64, rerollReward = 1, spawns = {
    { id = "time_warden", row = 1, col = 3.92, isBoss = true }, { id = "disruptor", row = 0, col = 3.25 }, { id = "mimic", row = 2, col = 3.35 },
  }},
  { wave = 11, name = "Glacier Choir",     biome = "frozen_kingdom", scale = 4.70, goldReward = 70, rerollReward = 2, spawns = {
    { id = "summoner", row = 0, col = 3.70 }, { id = "healer", row = 2, col = 3.75 }, { id = "assassin", row = 1, col = 3.45 }, { id = "shieldbearer", row = 0, col = 3.05 }, { id = "mimic", row = 2, col = 3.05 },
  }},
  { wave = 12, name = "The Reel Eater",    biome = "frozen_kingdom", scale = 5.20, goldReward = 120, rerollReward = 2, isJudgment = true, isBoss = true, spawns = {
    { id = "reel_eater", row = 1, col = 3.92, isBoss = true }, { id = "disruptor", row = 0, col = 3.25 }, { id = "healer", row = 2, col = 3.35 },
  }},
}

-- Brief §9.3 Unit Bonding (strengthens when pairs fight together!)
M.BONDS = {
  { id = "guardian_bond", name = "Guardian Bond", famA = "warrior",  famB = "spirit",   color = { 0.96, 0.82, 0.36 }, desc = "+12% Max HP & +8 ARM to bonded pair." },
  { id = "hunter_bond",   name = "Hunter Bond",   famA = "archer",   famB = "beast",    color = { 0.44, 0.88, 0.50 }, desc = "+12% Crit & +0.15 SPD to bonded pair." },
  { id = "arcane_bond",   name = "Arcane Bond",   famA = "mage",     famB = "spirit",   color = { 0.72, 0.52, 0.96 }, desc = "+16 MAG & +20% Energy gain to pair." },
  { id = "ironwall_bond", name = "Ironwall Bond", famA = "guardian", famB = "warrior",  color = { 0.46, 0.74, 0.96 }, desc = "+14 ARM & +40 Shield on start." },
  { id = "pack_bond",     name = "Pack Bond",     famA = "beast",    famB = "beast",    color = { 0.92, 0.62, 0.30 }, desc = "+15% ATK & +12% SPD to beasts." },
  { id = "storm_bond",    name = "Storm Bond",    famA = "archer",   famB = "mage",     color = { 0.42, 0.90, 0.98 }, desc = "+14% ATK/MAG to bonded pair." },
}

-- Brief §9.5 Destiny Engine global modifiers
M.DESTINY_MODS = {
  { id = "glass_cannon", name = "Glass Cannon", color = { 0.96, 0.38, 0.34 }, desc = "All allies +45% ATK/MAG, -25% Max HP." },
  { id = "eagle_eye",    name = "Eagle Eye",    color = { 0.46, 0.90, 0.54 }, desc = "Ranged allies +1.2 Range & +12% Crit." },
  { id = "gilded",       name = "Gilded Fate",  color = { 0.96, 0.82, 0.28 }, desc = "+35 bonus Gold on clearing this wave." },
  { id = "chain_crit",   name = "Chain Sparks", color = { 0.98, 0.72, 0.26 }, desc = "Crits blast nearby enemies for 35% DMG." },
  { id = "blood_oath",   name = "Blood Oath",   color = { 0.88, 0.28, 0.46 }, desc = "Healing disabled; allies gain +35% DMG." },
  { id = "iron_tide",    name = "Iron Tide",    color = { 0.48, 0.76, 0.96 }, desc = "All allies +22 ARM & start with 60 Shield." },
}

-- Brief §9.2 Fate Debt Pacts
M.DEBT_PACTS = {
  { id = "quick_loan",  name = "Coin Advance",    debt = 0.14, gold = 55, rerolls = 0, wildTokens = 0, desc = "+55g immediately. (+14% Debt)" },
  { id = "extra_spins", name = "Borrowed Spins",  debt = 0.16, gold = 25, rerolls = 3, wildTokens = 0, desc = "+25g & +3 Rerolls. (+16% Debt)" },
  { id = "wild_gift",   name = "Wild Bargain",    debt = 0.20, gold = 0,  rerolls = 0, wildTokens = 2, desc = "+2 Wild Tokens. (+20% Debt)" },
  { id = "rare_forge",  name = "Duplicate Oath",  debt = 0.25, gold = 40, rerolls = 1, wildTokens = 1, duplicateNext = true, desc = "Next summon clones itself! (+25% Debt)" },
}

-- Brief §9.6 Five Rival Commanders (Elite Duel encounters!)
M.RIVALS = {
  { id = "collector",   name = "The Collector",   theme = "Swarm",       color = { 0.92, 0.68, 0.30 }, desc = "Deploys massive waves of skirmishers.", spawns = { "swarmer", "swarmer", "swarmer", "archer", "swarmer" } },
  { id = "alchemist",   name = "The Alchemist",   theme = "Venom",       color = { 0.52, 0.90, 0.34 }, desc = "Uses blight hexers & healers.", spawns = { "disruptor", "healer", "shieldbearer", "archer" } },
  { id = "engineer",    name = "The Engineer",    theme = "Fortress",    color = { 0.52, 0.74, 0.92 }, desc = "Armored walls guarding bolt artillery.", spawns = { "shieldbearer", "shieldbearer", "archer", "archer" } },
  { id = "necromancer", name = "The Necromancer", theme = "Summons",     color = { 0.78, 0.42, 0.96 }, desc = "Callers & shades overwhelm backlines.", spawns = { "summoner", "assassin", "healer", "swarmer" } },
  { id = "gambler",     name = "The Gambler",     theme = "Chaos",       color = { 0.96, 0.36, 0.52 }, desc = "Mimics & disruptors scramble tactics.", spawns = { "mimic", "mimic", "disruptor", "assassin" } },
}

-- Brief §9.1 All 8 Branching Map Nodes!
M.MAP_NODES = {
  { id = "blacksmith", name = "Blacksmith",       tag = "UPGRADE",  color = { 0.96, 0.62, 0.28 }, desc = "Sharpen equipment / +6 ATK to entire army." },
  { id = "shrine",     name = "Ancient Shrine",   tag = "BLESS",    color = { 0.46, 0.88, 0.62 }, desc = "Heal full army & grant +30 Max HP." },
  { id = "merchant",   name = "Merchant Cart",    tag = "SHOP",     color = { 0.96, 0.82, 0.32 }, desc = "Open discounted Merchant stock & deals." },
  { id = "temple",     name = "Corrupted Temple", tag = "RISK",     color = { 0.92, 0.34, 0.44 }, desc = "Trade 1 Life (or +22% Debt) for a rare Core + 40g." },
  { id = "vault",      name = "Treasure Cave",    tag = "LOOT",     color = { 0.98, 0.86, 0.36 }, desc = "+65g, +1 Reroll, +1 Wild Token." },
  { id = "library",    name = "Forgotten Library", tag = "CORE",    color = { 0.44, 0.82, 0.98 }, desc = "Discover 1 free Core or +2 Essence." },
  { id = "nest",       name = "Monster Nest",     tag = "ELITE",    color = { 0.94, 0.42, 0.28 }, desc = "Bonus Rival Duel (+75g, +2 Essence, +14% Debt)." },
  { id = "portal",     name = "Mysterious Portal", tag = "MYSTERY", color = { 0.78, 0.46, 0.98 }, desc = "Random high-value boon (wild, relic, or gold)." },
}

-- Brief §8.3 Synergy Index (20 Curated Build Synergies!)
M.SYNERGIES = {
  { id = "s01", name = "Venom Crit Engine",     tags = "Skirmisher + Venom Vial + Spark Core",        effect = "Rapid crit arrows spread poison & chain sparks." },
  { id = "s02", name = "Fortress Mirror",       tags = "Ironclad + Mirror Core + Ward Bell",          effect = "Locks frontlines with stacking shields." },
  { id = "s03", name = "Echo Swarm",            tags = "Echo Core + Warg Rider + Pack Core",          effect = "Multiplies summons & grants bonus gold/match." },
  { id = "s04", name = "Blood Reckoning",       tags = "Blood Core + Berserker Ring + Rift Berserker", effect = "Massive low-HP crit lifesteal blender." },
  { id = "s05", name = "Immortal Vanguard",     tags = "Sun Paladin + Wisp + Guardian Bond",          effect = "Endless shields and paired healing." },
  { id = "s06", name = "Glacial Lock",          tags = "Frost Oracle + Frost Affinity + Frozen Biome", effect = "Perma-chills approaching enemy waves." },
  { id = "s07", name = "Cinder Cascade",        tags = "Pyro Savant + Flame Sword + Volcanic Lands",  effect = "Triple-stacking burn ticks across lanes." },
  { id = "s08", name = "Arcane Turbo",          tags = "Arcanist + Mana Crystal + Arcane Bond",       effect = "Doubles special cast frequency." },
  { id = "s09", name = "Debt Baron",            tags = "Fortune Seeker + Debt Seal + Fate Debt",      effect = "Huge borrowed gold at half enemy penalty." },
  { id = "s10", name = "Chrono Crank",          tags = "Mechanic + Chrono Core + Brass Clock",        effect = "Endless column rerolls every wave." },
  { id = "s11", name = "Thorn Wall",            tags = "Thorn Bastion + Thorn Crown + Iron Plate",    effect = "Reflects melee damage back at swarmers." },
  { id = "s12", name = "Blight Garden",         tags = "Plaguewright + Nature Core + Mire Apothecary", effect = "AoE poison plus constant team regen." },
  { id = "s13", name = "Sniper Perch",          tags = "Deadeye + Eagle Lens + Eagle Eye Destiny",    effect = "Cross-map guaranteed boss-slaying crits." },
  { id = "s14", name = "Dragon Charge",         tags = "Dragon Rider + Stormfeather + Pack Core",     effect = "Hyper-fast flame charge into backlines." },
  { id = "s15", name = "Mortar Storm",          tags = "Siege Master + Spark Core + Chain Sparks",    effect = "Splash crits chain lightning across hordes." },
  { id = "s16", name = "Wild Factory",          tags = "Chaos Core + Scholar + Fortune Charge",       effect = "Frequent jackpots and wild conversions." },
  { id = "s17", name = "Vampiric Pack",         tags = "Alpha Fang + Vampiric Fang + Bloodthirsty",   effect = "Sustain brawling that scales per kill." },
  { id = "s18", name = "Greedy Treasurer",      tags = "Greedy Trait + Golden Ledger + Forge Core",   effect = "Stacking gold boosts raw attack power." },
  { id = "s19", name = "Sanctuary Choir",       tags = "Sun Seraph + Nature Core + Lifeblood Vial",  effect = "Team-wide burst heals outlast attrition." },
  { id = "s20", name = "Dominion Odds",         tags = "Dominion Core + Lucky Gear + Symbol Lock",    effect = "Precision reels for fast unit evolution." },
}

M.ACHIEVEMENTS = {
  { id = "first_win",      name = "Forge Victor",    desc = "Clear Wave 12 Campaign." },
  { id = "first_jackpot",  name = "Triple Wild",     desc = "Hit a 3× Wild Jackpot." },
  { id = "five_evos",      name = "Apex Army",       desc = "Evolve 5 units across runs." },
  { id = "boss_slayer",    name = "Gatebreaker Down", desc = "Defeat a Boss encounter." },
  { id = "reel_survivor",  name = "Unbroken Reels",  desc = "Defeat The Reel Eater." },
  { id = "debt_daredevil", name = "Fate Gambler",    desc = "Clear a wave with 30%+ Fate Debt." },
  { id = "bond_master",    name = "Oathbound",       desc = "Activate 2 Unit Bonds in one run." },
  { id = "boss_rush_win",  name = "Boss Gauntlet",   desc = "Clear Boss Rush mode." },
  { id = "collector",      name = "Scholar of Ash",  desc = "Discover 8 unique units." },
  { id = "rich_run",       name = "Gilded Vault",    desc = "Hold 200+ Gold in a run." },
}

M.META_UPGRADES = {
  -- Clean 3-lane constellation layout (ZERO vertical or horizontal overlap!)
  -- Economy Branch (Gold — top lane y=19)
  { id = "start_gold",      branch = "economy", req = nil,             x = 11, y = 50, short = "Purse",   name = "Guild Purse",      cost = 25, bonus = "+22g Start",  desc = "+22 starting Gold every run." },
  { id = "start_essence",   branch = "economy", req = "start_gold",    x = 34, y = 19, short = "Flask",   name = "Aether Flask",     cost = 35, bonus = "+2 Essence",  desc = "+2 starting Essence every run." },
  { id = "shop_slot",       branch = "economy", req = "start_essence", x = 60, y = 19, short = "Stall",   name = "Extra Stall",      cost = 45, bonus = "+1 Shop",     desc = "+1 Forge Shop offer slot." },
  { id = "lucky_dividend",  branch = "economy", req = "shop_slot",     x = 87, y = 19, short = "Dividend",name = "War Dividend",     cost = 55, bonus = "+12g/Win",    desc = "+12 Gold after every win." },
  -- Combat Branch (Crimson — middle lane y=50)
  { id = "combat_might",    branch = "combat",  req = "start_gold",    x = 33, y = 50, short = "Blades",  name = "Forged Blades",    cost = 30, bonus = "+15% ATK",    desc = "+15% ATK & MAG to all allies." },
  { id = "combat_iron",     branch = "combat",  req = "combat_might",  x = 52, y = 50, short = "Mail",    name = "Tempered Mail",    cost = 40, bonus = "+15% HP",     desc = "+15% Max HP & +10 ARM." },
  { id = "combat_crit",     branch = "combat",  req = "combat_iron",   x = 70, y = 50, short = "Edge",    name = "Keen Edge",        cost = 50, bonus = "+10% Crit",   desc = "+10% Crit Chance & +25% DMG." },
  { id = "combat_surge",    branch = "combat",  req = "combat_crit",   x = 89, y = 50, short = "Conduit", name = "Forge Conduit",    cost = 60, bonus = "50% Surge",   desc = "Begin battle at 50% Surge." },
  -- Tactics Branch (Cyan — bottom lane y=81)
  { id = "start_nudge",     branch = "tactics", req = "start_gold",    x = 33, y = 81, short = "Nudge",   name = "Brass Nudge",      cost = 30, bonus = "+1 Nudge",    desc = "+1 Nudge & +1 Rotate charge." },
  { id = "shop_discount",   branch = "tactics", req = "start_nudge",   x = 52, y = 81, short = "Charter", name = "Trade Charter",    cost = 45, bonus = "-15% Shop",   desc = "-15% Forge Shop prices." },
  { id = "tactics_cap",     branch = "tactics", req = "shop_discount", x = 70, y = 81, short = "Banner",  name = "War Banner",       cost = 55, bonus = "+1 Cap",      desc = "+1 Max Army Cap." },
  { id = "unlock_frost",    branch = "tactics", req = "tactics_cap",   x = 89, y = 81, short = "FrostKey",name = "Frost Key",        cost = 60, bonus = "+1 Wild",     desc = "+1 Wild Token & Frostveil." },
}

return M
