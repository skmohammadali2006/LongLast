-- LongLast LÖVE2D — Full 4x10-Node Branching Arena World Maps
local M = {}

M.ARENA_ORDER = { "ancient_forest", "void_realm", "volcanic_lands", "frozen_kingdom", "sky_citadel", "sunken_sanctum", "obsidian_caldera", "starlight_nexus" }

M.MAPS = {
  ancient_forest = {
    id = "ancient_forest", name = "Sunlit Glade", short = "Glade", accent = { 0.29, 0.87, 0.50 },
    rule = "+10% Heal Potency", startWave = 1, baseScale = 1.15, bossId = "gatebreaker",
    enemies = { "swarmer", "shieldbearer", "archer", "goblin_raider", "bone_crossbow", "healer" },
    nodes = {
      { id = "g1",  x = 50, y = 90, type = "battle",   name = "Oak Crossing",     next = { "g2" }, reward = "+40g" },
      { id = "g2",  x = 26, y = 80, type = "treasure", name = "Millbrook Cache",  next = { "g3" },       reward = "+55g · +1 Wild" },
      { id = "g3",  x = 74, y = 72, type = "elite",    name = "Goblin Bridge",    next = { "g4" }, reward = "+65g · +1R · +1E" },
      { id = "g4",  x = 24, y = 62, type = "shop",     name = "Meadow Merchant",  next = { "g5" },       reward = "Forge Shop" },
      { id = "g5",  x = 72, y = 54, type = "shrine",   name = "Sunlit Shrine",    next = { "g6" }, reward = "Full Heal · +15 HP" },
      { id = "g6",  x = 28, y = 45, type = "battle",   name = "Bramble Outpost",  next = { "g7" },       reward = "+50g" },
      { id = "g7",  x = 76, y = 37, type = "treasure", name = "Ranger Stash",     next = { "g8" }, reward = "+55g · +1 Wild" },
      { id = "g8",  x = 32, y = 27, type = "elite",    name = "Iron Watch",       next = { "g9" },      reward = "+65g · +1R · +1E" },
      { id = "g9",  x = 68, y = 19, type = "shrine",   name = "Dawn Fountain",    next = { "g10" },      reward = "Full Heal · +15 HP" },
      { id = "g10", x = 50, y = 9, type = "boss",     name = "Gatebreaker Keep", next = {},             reward = "+95g · +25◆", bossId = "gatebreaker" },
    },
  },
  void_realm = {
    id = "void_realm", name = "Deep Cavern", short = "Cavern", accent = { 0.22, 0.74, 0.97 },
    rule = "+10% MAG & Spirit", startWave = 4, baseScale = 1.60, bossId = "mirror_queen",
    enemies = { "swarmer", "disruptor", "assassin", "shieldbearer", "dusk_stalker", "hex_acolyte" },
    nodes = {
      { id = "c1",  x = 50, y = 90, type = "battle",   name = "Sunken Stairs",    next = { "c2" }, reward = "+50g" },
      { id = "c2",  x = 26, y = 80, type = "shrine",   name = "Echo Spring",      next = { "c3" },       reward = "Full Heal · +15 HP" },
      { id = "c3",  x = 74, y = 72, type = "battle",   name = "Hexer Gallery",    next = { "c4" }, reward = "+55g" },
      { id = "c4",  x = 24, y = 62, type = "elite",    name = "Crystal Vein",     next = { "c5" },       reward = "+65g · +1R · +1E" },
      { id = "c5",  x = 72, y = 54, type = "shop",     name = "Cave Stall",       next = { "c6" },       reward = "Forge Shop" },
      { id = "c6",  x = 28, y = 45, type = "treasure", name = "Mimic Hoard",      next = { "c7" },       reward = "+55g · +1 Wild" },
      { id = "c7",  x = 76, y = 37, type = "elite",    name = "Shadow Pit",       next = { "c8" }, reward = "+65g · +1R · +1E" },
      { id = "c8",  x = 32, y = 27, type = "shrine",   name = "Lantern Altar",    next = { "c9" },      reward = "Full Heal · +15 HP" },
      { id = "c9",  x = 68, y = 19, type = "shop",     name = "Relic Smith",      next = { "c10" },      reward = "Forge Shop" },
      { id = "c10", x = 50, y = 9, type = "boss",     name = "Mirror Vault",     next = {},             reward = "+95g · +25◆", bossId = "mirror_queen" },
    },
  },
  volcanic_lands = {
    id = "volcanic_lands", name = "Redrock Canyon", short = "Canyon", accent = { 0.98, 0.57, 0.24 },
    rule = "Enhanced Burn DoT", startWave = 7, baseScale = 2.10, bossId = "ash_colossus",
    enemies = { "shieldbearer", "archer", "healer", "mimic", "magma_brute", "plague_mender" },
    nodes = {
      { id = "r1",  x = 50, y = 90, type = "battle",   name = "Dust Trail",       next = { "r2" }, reward = "+60g" },
      { id = "r2",  x = 26, y = 80, type = "shop",     name = "Caravan Tent",     next = { "r3" },       reward = "Forge Shop" },
      { id = "r3",  x = 74, y = 72, type = "treasure", name = "Fossil Cache",     next = { "r4" }, reward = "+55g · +1 Wild" },
      { id = "r4",  x = 24, y = 62, type = "elite",    name = "Canyon Ambush",    next = { "r5" },       reward = "+65g · +1R · +1E" },
      { id = "r5",  x = 72, y = 54, type = "shrine",   name = "Mirage Oasis",     next = { "r6" },       reward = "Full Heal · +15 HP" },
      { id = "r6",  x = 28, y = 45, type = "battle",   name = "Mesa Pass",        next = { "r7" },       reward = "+65g" },
      { id = "r7",  x = 76, y = 37, type = "elite",    name = "Bone Gorge",       next = { "r8" }, reward = "+65g · +1R · +1E" },
      { id = "r8",  x = 32, y = 27, type = "treasure", name = "Sun Vault",        next = { "r9" },      reward = "+55g · +1 Wild" },
      { id = "r9",  x = 68, y = 19, type = "shrine",   name = "Forge Idol",       next = { "r10" },      reward = "Full Heal · +15 HP" },
      { id = "r10", x = 50, y = 9, type = "boss",     name = "Colossus Crater",  next = {},             reward = "+95g · +25◆", bossId = "ash_colossus" },
    },
  },
  frozen_kingdom = {
    id = "frozen_kingdom", name = "Frostveil Citadel", short = "Frostveil", accent = { 0.49, 0.83, 0.99 },
    rule = "Enemy Chill -10% SPD", startWave = 10, baseScale = 2.65, bossId = "time_warden",
    enemies = { "shieldbearer", "summoner", "disruptor", "assassin", "void_caller", "chest_mimic" },
    nodes = {
      { id = "f1",  x = 50, y = 90, type = "battle",   name = "Snowline Gate",    next = { "f2" }, reward = "+70g" },
      { id = "f2",  x = 26, y = 80, type = "shrine",   name = "Hearth Camp",      next = { "f3" },       reward = "Full Heal · +15 HP" },
      { id = "f3",  x = 74, y = 72, type = "elite",    name = "Frozen Watch",     next = { "f4" }, reward = "+65g · +1R · +1E" },
      { id = "f4",  x = 24, y = 62, type = "treasure", name = "Glacier Vault",    next = { "f5" },       reward = "+55g · +1 Wild" },
      { id = "f5",  x = 72, y = 54, type = "shop",     name = "Summit Trader",    next = { "f6" },       reward = "Forge Shop" },
      { id = "f6",  x = 28, y = 45, type = "battle",   name = "Pine Approach",    next = { "f7" },       reward = "+75g" },
      { id = "f7",  x = 76, y = 37, type = "elite",    name = "Frost Bridge",     next = { "f8" }, reward = "+65g · +1R · +1E" },
      { id = "f8",  x = 32, y = 27, type = "shop",     name = "Armory Alcove",    next = { "f9" },      reward = "Forge Shop" },
      { id = "f9",  x = 68, y = 19, type = "shrine",   name = "Aether Brazier",   next = { "f10" },      reward = "Full Heal · +15 HP" },
      { id = "f10", x = 50, y = 9, type = "boss",     name = "Time Spire",       next = {},             reward = "Victory!", bossId = "time_warden" },
    },
  },
  sky_citadel = {
    id = "sky_citadel", name = "Sky Citadel", short = "Sky", accent = { 0.99, 0.88, 0.28 },
    rule = "+10% SPD & +12% Crit", startWave = 1, baseScale = 1.35, bossId = "gatebreaker",
    enemies = { "archer", "shieldbearer", "swarmer", "goblin_raider", "bone_crossbow", "plague_mender" },
    nodes = {
      { id = "s1", x = 50, y = 90, type = "battle", name = "Cloud Terrace", next = { "s2" }, reward = "+50g" },
      { id = "s2", x = 26, y = 80, type = "treasure", name = "Gilded Reliquary", next = { "s3" }, reward = "+60g · +1 Wild" },
      { id = "s3", x = 74, y = 72, type = "elite", name = "Gale Archway", next = { "s4" }, reward = "+70g · +1R · +1E" },
      { id = "s4", x = 24, y = 62, type = "shop", name = "Cloud Bazaar", next = { "s5" }, reward = "Forge Shop" },
      { id = "s5", x = 72, y = 54, type = "shrine", name = "Sun Altar", next = { "s6" }, reward = "Full Heal · +15 HP" },
      { id = "s6", x = 28, y = 45, type = "battle", name = "Bridge of Dawn", next = { "s7" }, reward = "+60g" },
      { id = "s7", x = 76, y = 37, type = "treasure", name = "Banner Cache", next = { "s8" }, reward = "+60g · +1 Wild" },
      { id = "s8", x = 32, y = 27, type = "elite", name = "Spire Guard", next = { "s9" }, reward = "+75g · +1R · +1E" },
      { id = "s9", x = 68, y = 19, type = "shrine", name = "Zephyr Font", next = { "s10" }, reward = "Full Heal · +15 HP" },
      { id = "s10", x = 50, y = 9, type = "boss", name = "Golden Keep", next = {}, reward = "+110g · +25 Emb", bossId = "gatebreaker" },
    },
  },
  sunken_sanctum = {
    id = "sunken_sanctum", name = "Sunken Sanctum", short = "Sunken", accent = { 0.18, 0.83, 0.75 },
    rule = "Tidal Mend & +15% MAG", startWave = 4, baseScale = 1.75, bossId = "mirror_queen",
    enemies = { "disruptor", "healer", "shieldbearer", "assassin", "plague_mender", "void_caller" },
    nodes = {
      { id = "u1", x = 50, y = 90, type = "battle", name = "Flooded Gate", next = { "u2" }, reward = "+55g" },
      { id = "u2", x = 26, y = 80, type = "shrine", name = "Coral Spring", next = { "u3" }, reward = "Full Heal · +15 HP" },
      { id = "u3", x = 74, y = 72, type = "battle", name = "Aqueduct Walk", next = { "u4" }, reward = "+60g" },
      { id = "u4", x = 24, y = 62, type = "elite", name = "Statue Hall", next = { "u5" }, reward = "+75g · +1R · +1E" },
      { id = "u5", x = 72, y = 54, type = "shop", name = "Pearl Diver", next = { "u6" }, reward = "Forge Shop" },
      { id = "u6", x = 28, y = 45, type = "treasure", name = "Jade Chest", next = { "u7" }, reward = "+65g · +1 Wild" },
      { id = "u7", x = 76, y = 37, type = "elite", name = "Tide Basin", next = { "u8" }, reward = "+75g · +1R · +1E" },
      { id = "u8", x = 32, y = 27, type = "shrine", name = "Lagoon Altar", next = { "u9" }, reward = "Full Heal · +15 HP" },
      { id = "u9", x = 68, y = 19, type = "shop", name = "Relic Grotto", next = { "u10" }, reward = "Forge Shop" },
      { id = "u10", x = 50, y = 9, type = "boss", name = "Abyssal Throne", next = {}, reward = "+115g · +25 Emb", bossId = "mirror_queen" },
    },
  },
  obsidian_caldera = {
    id = "obsidian_caldera", name = "Obsidian Caldera", short = "Caldera", accent = { 0.98, 0.45, 0.09 },
    rule = "Magma Forge +35% Burn", startWave = 7, baseScale = 2.35, bossId = "cinder_colossus",
    enemies = { "shieldbearer", "archer", "summoner", "mimic", "magma_brute", "goblin_raider" },
    nodes = {
      { id = "o1", x = 50, y = 90, type = "battle", name = "Basalt Span", next = { "o2" }, reward = "+65g" },
      { id = "o2", x = 26, y = 80, type = "shop", name = "Cinder Smith", next = { "o3" }, reward = "Forge Shop" },
      { id = "o3", x = 74, y = 72, type = "treasure", name = "Magma Vault", next = { "o4" }, reward = "+70g · +1 Wild" },
      { id = "o4", x = 24, y = 62, type = "elite", name = "Chain Pillar", next = { "o5" }, reward = "+80g · +1R · +1E" },
      { id = "o5", x = 72, y = 54, type = "shrine", name = "Ember Brazier", next = { "o6" }, reward = "Full Heal · +15 HP" },
      { id = "o6", x = 28, y = 45, type = "battle", name = "Lava Falls", next = { "o7" }, reward = "+70g" },
      { id = "o7", x = 76, y = 37, type = "elite", name = "Slag Rampart", next = { "o8" }, reward = "+80g · +1R · +1E" },
      { id = "o8", x = 32, y = 27, type = "treasure", name = "Pyre Hoard", next = { "o9" }, reward = "+70g · +1 Wild" },
      { id = "o9", x = 68, y = 19, type = "shrine", name = "Anvil Shrine", next = { "o10" }, reward = "Full Heal · +15 HP" },
      { id = "o10", x = 50, y = 9, type = "boss", name = "Caldera Heart", next = {}, reward = "+125g · +25 Emb", bossId = "cinder_colossus" },
    },
  },
  starlight_nexus = {
    id = "starlight_nexus", name = "Starlight Nexus", short = "Starlight", accent = { 0.75, 0.52, 0.99 },
    rule = "+25% Energy & Astral Crits", startWave = 10, baseScale = 2.85, bossId = "reel_eater",
    enemies = { "disruptor", "summoner", "assassin", "mimic", "dusk_stalker", "hex_acolyte", "chest_mimic", "void_caller" },
    nodes = {
      { id = "n1", x = 50, y = 90, type = "battle", name = "Star Slab", next = { "n2" }, reward = "+75g" },
      { id = "n2", x = 26, y = 80, type = "shrine", name = "Astral Lens", next = { "n3" }, reward = "Full Heal · +15 HP" },
      { id = "n3", x = 74, y = 72, type = "elite", name = "Crystal Arch", next = { "n4" }, reward = "+85g · +1R · +1E" },
      { id = "n4", x = 24, y = 62, type = "treasure", name = "Nebula Chest", next = { "n5" }, reward = "+75g · +1 Wild" },
      { id = "n5", x = 72, y = 54, type = "shop", name = "Astrolabe Stall", next = { "n6" }, reward = "Forge Shop" },
      { id = "n6", x = 28, y = 45, type = "battle", name = "Rune Ring", next = { "n7" }, reward = "+80g" },
      { id = "n7", x = 76, y = 37, type = "elite", name = "Comet Crest", next = { "n8" }, reward = "+85g · +1R · +1E" },
      { id = "n8", x = 32, y = 27, type = "shop", name = "Star Merchant", next = { "n9" }, reward = "Forge Shop" },
      { id = "n9", x = 68, y = 19, type = "shrine", name = "Zenith Beacon", next = { "n10" }, reward = "Full Heal · +15 HP" },
      { id = "n10", x = 50, y = 9, type = "boss", name = "Nexus Sovereign", next = {}, reward = "Nexus Victory!", bossId = "reel_eater" },
    },
  },
}

M.NODE_COLORS = {
  battle   = { 0.89, 0.91, 0.94 },
  elite    = { 0.98, 0.44, 0.52 },
  shop     = { 0.96, 0.81, 0.37 },
  shrine   = { 0.29, 0.87, 0.50 },
  treasure = { 0.22, 0.74, 0.97 },
  boss     = { 0.99, 0.65, 0.65 },
}

function M.create_progress(biome_id)
  local m = M.MAPS[biome_id] or M.MAPS.ancient_forest
  return {
    biomeId = m.id,
    cleared = {},
    available = { m.nodes[1].id },
    currentNodeId = nil,
    completedArenas = {},
  }
end

function M.is_arena_cleared(prog)
  if not prog then return false end
  local m = M.MAPS[prog.biomeId] or M.MAPS.ancient_forest
  for _, n in ipairs(m.nodes) do
    if n.type == "boss" then
      return prog.cleared and prog.cleared[n.id] == true or false
    end
  end
  return false
end

function M.get_node(biome_id, node_id)
  local m = M.MAPS[biome_id] or M.MAPS.ancient_forest
  for _, n in ipairs(m.nodes) do
    if n.id == node_id then return n end
  end
  return nil
end

function M.mark_cleared(prog, node_id)
  if not prog then return prog end
  local m = M.MAPS[prog.biomeId] or M.MAPS.ancient_forest
  local node = M.get_node(m.id, node_id)
  if not node then return prog end
  prog.cleared = prog.cleared or {}
  prog.cleared[node_id] = true
  prog.currentNodeId = node_id
  local next_av = {}
  local seen = {}
  for _, nid in ipairs(node.next or {}) do
    if not prog.cleared[nid] and not seen[nid] then
      seen[nid] = true
      next_av[#next_av + 1] = nid
    end
  end
  prog.available = next_av
  if node.type == "boss" then
    prog.available = {}
    prog.completedArenas = prog.completedArenas or {}
    prog.completedArenas[m.id] = true
  end
  return prog
end

function M.next_biome(biome_id)
  for i, id in ipairs(M.ARENA_ORDER) do
    if id == biome_id and i < #M.ARENA_ORDER then return M.ARENA_ORDER[i + 1] end
  end
  return nil
end

function M.build_wave(biome_id, node_id)
  local m = M.MAPS[biome_id] or M.MAPS.ancient_forest
  local n = M.get_node(m.id, node_id) or m.nodes[1]
  local pool = m.enemies or { "swarmer", "shieldbearer", "archer" }
  local n_idx = 1
  for ni, nd in ipairs(m.nodes or {}) do if nd.id == n.id then n_idx = ni; break end end
  local function pick_e(off)
    return pool[((n_idx - 1 + off) % #pool) + 1] or pool[1]
  end
  local spawns = {}
  if n.type == "boss" then
    spawns = {
      { id = n.bossId or m.bossId, row = 1, col = 3.92, isBoss = true },
      { id = pick_e(0), row = 0, col = 3.25 },
      { id = pick_e(1), row = 2, col = 3.35 },
    }
  elseif n.type == "elite" then
    spawns = {
      { id = pick_e(0), row = 0, col = 3.50 },
      { id = pick_e(1), row = 1, col = 3.05 },
      { id = pick_e(2), row = 2, col = 3.55 },
      { id = pick_e(3), row = 1, col = 3.98 },
    }
  else
    spawns = {
      { id = pick_e(0), row = 0, col = 3.45 },
      { id = pick_e(1), row = 1, col = 3.98 },
      { id = pick_e(2), row = 2, col = 3.35 },
    }
  end
  local row_idx = math.floor((100 - (n.y or 50)) / 18)
  local wave_num = math.max(1, m.startWave + math.min(2, math.floor(row_idx / 2)))
  -- Count combat levels (battle/elite/boss) so the 1st 3 actual fights in every arena get -30% villain power!
  local fight_idx = 0
  for _, nd in ipairs(m.nodes or {}) do
    if nd.type == "battle" or nd.type == "elite" or nd.type == "boss" then
      fight_idx = fight_idx + 1
      if nd.id == n.id then break end
    end
  end
  local is_early = (fight_idx >= 1 and fight_idx <= 3 and n.type ~= "boss")
  local base_scale = m.baseScale * (n.type == "boss" and 1.35 or n.type == "elite" and 1.18 or (1.0 + row_idx * 0.06))
  -- 1st 3 combat levels: -30% then -20% more (0.70 * 0.80 = 0.56), compounding +12%/level!
  -- Level 4+: compounds +14%/level across all remaining fights & boss!
  local final_scale
  if is_early then
    final_scale = tonumber(string.format("%.3f", base_scale * 0.56 * (1.12 ^ (fight_idx - 1))))
  else
    final_scale = tonumber(string.format("%.3f", base_scale * (1.14 ^ math.max(0, fight_idx - 3))))
  end
  return {
    isMapNode = true,
    wave = wave_num,
    biome = m.id,
    name = (n.type == "elite" and "ELITE: " or "") .. n.name,
    isBoss = n.type == "boss",
    isJudgment = n.type == "boss",
    earlyArenaNerf = is_early,
    scale = final_scale,
    goldReward = n.type == "boss" and 95 or n.type == "elite" and 65 or (40 + row_idx * 5),
    rerollReward = n.type == "boss" and 2 or (n.type == "elite" and 1 or 0),
    spawns = spawns,
  }
end

return M
