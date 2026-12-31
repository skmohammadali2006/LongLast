-- Wave Director: Campaign(12), Endless(13+), Boss Rush(5/5), Daily Seed, Rival Duels & Branching Map(8 nodes)
local meta = require("src.data.meta")
local content = require("src.data.content")

local M = {}

local BOSS_ORDER = { "gatebreaker", "mirror_queen", "ash_colossus", "time_warden", "reel_eater" }

function M.get_wave_def(wave_num, mode, preferred_biome)
  if mode == "boss_rush" then
    local idx = math.min(#BOSS_ORDER, math.max(1, wave_num))
    local bid = BOSS_ORDER[idx]
    local biome_ids = { "ancient_forest", "void_realm", "volcanic_lands", "frozen_kingdom", "frozen_kingdom" }
    return {
      wave = idx, name = content.BOSSES[bid].name, biome = preferred_biome or biome_ids[idx],
      scale = 1.45 + (idx - 1) * 0.62, goldReward = 65 + idx * 12, rerollReward = 2,
      isBoss = true, isJudgment = idx == #BOSS_ORDER,
      spawns = {
        { id = bid, row = 1, col = 4, isBoss = true },
        { id = idx >= 3 and "healer" or "swarmer", row = 0, col = 4 },
      },
    }
  end
  if wave_num <= #meta.WAVES then
    local base = meta.WAVES[wave_num]
    if preferred_biome and preferred_biome ~= "" and preferred_biome ~= base.biome then
      local copy = {}
      for k, v in pairs(base) do copy[k] = v end
      copy.biome = preferred_biome
      return copy
    end
    return base
  end
  -- Endless Wave (W13+) — rotates through ALL 8 enemy archetypes & ALL 5 bosses!
  local extra = wave_num - #meta.WAVES
  local biomes = { "ancient_forest", "void_realm", "volcanic_lands", "frozen_kingdom", "sky_citadel", "sunken_sanctum", "obsidian_caldera", "starlight_nexus" }
  local all_enemies = { "swarmer", "shieldbearer", "archer", "assassin", "healer", "summoner", "disruptor", "mimic" }
  local biome = preferred_biome or biomes[((extra - 1) % #biomes) + 1]
  local is_boss = (wave_num % 4 == 0)
  local spawns = {
    { id = is_boss and BOSS_ORDER[((extra - 1) % #BOSS_ORDER) + 1] or all_enemies[((extra + 1) % #all_enemies) + 1], row = 1, col = 3.95, isBoss = is_boss },
    { id = all_enemies[((extra + 0) % #all_enemies) + 1], row = 0, col = 3.50 },
    { id = all_enemies[((extra + 2) % #all_enemies) + 1], row = 2, col = 3.50 },
    { id = all_enemies[((extra + 3) % #all_enemies) + 1], row = 0, col = 3.05 },
    { id = all_enemies[((extra + 4) % #all_enemies) + 1], row = 2, col = 3.98 },
  }
  local base_top = meta.WAVES[#meta.WAVES].scale
  return {
    wave = wave_num, name = "Endless Wave " .. wave_num, biome = biome,
    scale = tonumber(string.format("%.2f", base_top * (1.16 ^ extra))), goldReward = 64 + extra * 6, rerollReward = 2,
    isBoss = is_boss, isJudgment = false, spawns = spawns,
  }
end

function M.build_rival_wave(rival_id, current_wave, preferred_biome)
  local rival = nil
  for _, r in ipairs(meta.RIVALS) do if r.id == rival_id then rival = r; break end end
  rival = rival or meta.RIVALS[1]
  local spawns = {}
  for i, eid in ipairs(rival.spawns) do
    spawns[#spawns + 1] = { id = eid, row = (i - 1) % 3, col = i > 3 and 3 or 4 }
  end
  return {
    wave = current_wave, name = "Rival: " .. rival.name,
    biome = preferred_biome or "volcanic_lands", scale = 1.0 + current_wave * 0.24,
    goldReward = 75, rerollReward = 2, isRival = true, spawns = spawns,
  }
end

function M.get_daily_challenge()
  local date_str = os.date("%Y-%m-%d")
  local rules = {
    { id = "double_wild", name = "Aether Storm",  desc = "Start with +2 Wild Tokens & Echo Core." },
    { id = "pack_hunt",   name = "Pack Alpha",    desc = "Start with Pack Core & bonus Warg Rider." },
    { id = "blood_pact",  name = "Crimson Trial", desc = "Start with Blood Core & +40g." },
    { id = "no_reroll",   name = "Locked Fate",   desc = "0 starting rerolls; +60g bonus." },
  }
  local h = 0
  for i = 1, #date_str do h = (h * 31 + date_str:byte(i)) % 1000 end
  return { date = date_str, seed = "DAILY-" .. date_str, rule = rules[(h % #rules) + 1] }
end

function M.generate_map_choices(rng)
  local shuffled = rng:shuffle(meta.MAP_NODES)
  return { shuffled[1], shuffled[2], shuffled[3] }
end

return M
