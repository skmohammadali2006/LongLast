-- FATEFORGE LÖVE2D — Full 4x10-Node Branching Arena World Maps
local M = {}

M.ARENA_ORDER = { "ancient_forest", "void_realm", "volcanic_lands", "frozen_kingdom" }

M.MAPS = {
  ancient_forest = {
    id = "ancient_forest", name = "Sunlit Glade", short = "Glade", accent = { 0.29, 0.87, 0.50 },
    rule = "+10% Heal Potency", startWave = 1, baseScale = 0.92, bossId = "gatebreaker",
    enemies = { "swarmer", "shieldbearer", "archer" },
    nodes = {
      { id = "g1",  x = 50, y = 88, type = "battle",   name = "Oak Crossing",     next = { "g2", "g3" }, reward = "+40g" },
      { id = "g2",  x = 24, y = 72, type = "treasure", name = "Millbrook Cache",  next = { "g4" },       reward = "+55g · +1 Wild" },
      { id = "g3",  x = 76, y = 72, type = "elite",    name = "Goblin Bridge",    next = { "g4", "g5" }, reward = "+65g · +1R · +1E" },
      { id = "g4",  x = 28, y = 55, type = "shop",     name = "Meadow Merchant",  next = { "g6" },       reward = "Forge Shop" },
      { id = "g5",  x = 72, y = 55, type = "shrine",   name = "Sunlit Shrine",    next = { "g6", "g7" }, reward = "Full Heal · +15 HP" },
      { id = "g6",  x = 22, y = 38, type = "battle",   name = "Bramble Outpost",  next = { "g8" },       reward = "+50g" },
      { id = "g7",  x = 78, y = 38, type = "treasure", name = "Ranger Stash",     next = { "g8", "g9" }, reward = "+55g · +1 Wild" },
      { id = "g8",  x = 32, y = 22, type = "elite",    name = "Iron Watch",       next = { "g10" },      reward = "+65g · +1R · +1E" },
      { id = "g9",  x = 68, y = 22, type = "shrine",   name = "Dawn Fountain",    next = { "g10" },      reward = "Full Heal · +15 HP" },
      { id = "g10", x = 50, y = 10, type = "boss",     name = "Gatebreaker Keep", next = {},             reward = "+95g · +25◆", bossId = "gatebreaker" },
    },
  },
  void_realm = {
    id = "void_realm", name = "Deep Cavern", short = "Cavern", accent = { 0.22, 0.74, 0.97 },
    rule = "+10% MAG & Spirit", startWave = 4, baseScale = 1.28, bossId = "mirror_queen",
    enemies = { "swarmer", "disruptor", "assassin", "shieldbearer" },
    nodes = {
      { id = "c1",  x = 50, y = 88, type = "battle",   name = "Sunken Stairs",    next = { "c2", "c3" }, reward = "+50g" },
      { id = "c2",  x = 24, y = 72, type = "shrine",   name = "Echo Spring",      next = { "c4" },       reward = "Full Heal · +15 HP" },
      { id = "c3",  x = 76, y = 72, type = "battle",   name = "Hexer Gallery",    next = { "c4", "c5" }, reward = "+55g" },
      { id = "c4",  x = 28, y = 55, type = "elite",    name = "Crystal Vein",     next = { "c6" },       reward = "+65g · +1R · +1E" },
      { id = "c5",  x = 72, y = 55, type = "shop",     name = "Cave Stall",       next = { "c7" },       reward = "Forge Shop" },
      { id = "c6",  x = 22, y = 38, type = "treasure", name = "Mimic Hoard",      next = { "c8" },       reward = "+55g · +1 Wild" },
      { id = "c7",  x = 78, y = 38, type = "elite",    name = "Shadow Pit",       next = { "c8", "c9" }, reward = "+65g · +1R · +1E" },
      { id = "c8",  x = 32, y = 22, type = "shrine",   name = "Lantern Altar",    next = { "c10" },      reward = "Full Heal · +15 HP" },
      { id = "c9",  x = 68, y = 22, type = "shop",     name = "Relic Smith",      next = { "c10" },      reward = "Forge Shop" },
      { id = "c10", x = 50, y = 10, type = "boss",     name = "Mirror Vault",     next = {},             reward = "+95g · +25◆", bossId = "mirror_queen" },
    },
  },
  volcanic_lands = {
    id = "volcanic_lands", name = "Redrock Canyon", short = "Canyon", accent = { 0.98, 0.57, 0.24 },
    rule = "Enhanced Burn DoT", startWave = 7, baseScale = 1.68, bossId = "ash_colossus",
    enemies = { "shieldbearer", "archer", "healer", "mimic" },
    nodes = {
      { id = "r1",  x = 50, y = 88, type = "battle",   name = "Dust Trail",       next = { "r2", "r3" }, reward = "+60g" },
      { id = "r2",  x = 24, y = 72, type = "shop",     name = "Caravan Tent",     next = { "r4" },       reward = "Forge Shop" },
      { id = "r3",  x = 76, y = 72, type = "treasure", name = "Fossil Cache",     next = { "r4", "r5" }, reward = "+55g · +1 Wild" },
      { id = "r4",  x = 28, y = 55, type = "elite",    name = "Canyon Ambush",    next = { "r6" },       reward = "+65g · +1R · +1E" },
      { id = "r5",  x = 72, y = 55, type = "shrine",   name = "Mirage Oasis",     next = { "r7" },       reward = "Full Heal · +15 HP" },
      { id = "r6",  x = 22, y = 38, type = "battle",   name = "Mesa Pass",        next = { "r8" },       reward = "+65g" },
      { id = "r7",  x = 78, y = 38, type = "elite",    name = "Bone Gorge",       next = { "r8", "r9" }, reward = "+65g · +1R · +1E" },
      { id = "r8",  x = 32, y = 22, type = "treasure", name = "Sun Vault",        next = { "r10" },      reward = "+55g · +1 Wild" },
      { id = "r9",  x = 68, y = 22, type = "shrine",   name = "Forge Idol",       next = { "r10" },      reward = "Full Heal · +15 HP" },
      { id = "r10", x = 50, y = 10, type = "boss",     name = "Colossus Crater",  next = {},             reward = "+95g · +25◆", bossId = "ash_colossus" },
    },
  },
  frozen_kingdom = {
    id = "frozen_kingdom", name = "Frostveil Citadel", short = "Frostveil", accent = { 0.49, 0.83, 0.99 },
    rule = "Enemy Chill -10% SPD", startWave = 10, baseScale = 2.05, bossId = "time_warden",
    enemies = { "shieldbearer", "summoner", "disruptor", "assassin" },
    nodes = {
      { id = "f1",  x = 50, y = 88, type = "battle",   name = "Snowline Gate",    next = { "f2", "f3" }, reward = "+70g" },
      { id = "f2",  x = 24, y = 72, type = "shrine",   name = "Hearth Camp",      next = { "f4" },       reward = "Full Heal · +15 HP" },
      { id = "f3",  x = 76, y = 72, type = "elite",    name = "Frozen Watch",     next = { "f4", "f5" }, reward = "+65g · +1R · +1E" },
      { id = "f4",  x = 28, y = 55, type = "treasure", name = "Glacier Vault",    next = { "f6" },       reward = "+55g · +1 Wild" },
      { id = "f5",  x = 72, y = 55, type = "shop",     name = "Summit Trader",    next = { "f7" },       reward = "Forge Shop" },
      { id = "f6",  x = 22, y = 38, type = "battle",   name = "Pine Approach",    next = { "f8" },       reward = "+75g" },
      { id = "f7",  x = 78, y = 38, type = "elite",    name = "Frost Bridge",     next = { "f8", "f9" }, reward = "+65g · +1R · +1E" },
      { id = "f8",  x = 32, y = 22, type = "shop",     name = "Armory Alcove",    next = { "f10" },      reward = "Forge Shop" },
      { id = "f9",  x = 68, y = 22, type = "shrine",   name = "Aether Brazier",   next = { "f10" },      reward = "Full Heal · +15 HP" },
      { id = "f10", x = 50, y = 10, type = "boss",     name = "Time Spire",       next = {},             reward = "Victory!", bossId = "time_warden" },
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
  }
end

function M.get_node(biome_id, node_id)
  local m = M.MAPS[biome_id] or M.MAPS.ancient_forest
  for _, n in ipairs(m.nodes) do
    if n.id == node_id then return n end
  end
  return nil
end

function M.mark_cleared(prog, node_id)
  local node = M.get_node(prog.biomeId, node_id)
  if not node then return prog end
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
  local spawns = {}
  if n.type == "boss" then
    spawns = {
      { id = n.bossId or m.bossId, row = 1, col = 4, isBoss = true },
      { id = m.enemies[1], row = 0, col = 4 },
      { id = m.enemies[2] or m.enemies[1], row = 2, col = 4 },
    }
  elseif n.type == "elite" then
    spawns = {
      { id = m.enemies[2] or m.enemies[1], row = 0, col = 4 },
      { id = m.enemies[3] or m.enemies[1], row = 1, col = 3 },
      { id = m.enemies[1], row = 2, col = 4 },
      { id = m.enemies[4] or m.enemies[2] or m.enemies[1], row = 1, col = 4 },
    }
  else
    spawns = {
      { id = m.enemies[1], row = 0, col = 4 },
      { id = m.enemies[2] or m.enemies[1], row = 1, col = 4 },
      { id = m.enemies[3] or m.enemies[1], row = 2, col = 4 },
    }
  end
  return {
    wave = m.startWave,
    biome = m.id,
    name = n.name,
    isBoss = n.type == "boss",
    isJudgment = n.type == "boss",
    scale = m.baseScale * (n.type == "boss" and 1.35 or n.type == "elite" and 1.18 or 1.0),
    goldReward = n.type == "boss" and 95 or n.type == "elite" and 65 or 48,
    rerollReward = n.type == "boss" and 2 or 1,
    spawns = spawns,
  }
end

return M
