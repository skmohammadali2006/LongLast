-- LongLast remote balance and arena configuration.
-- Bundled game values are captured once and restored before every remote update.
-- Invalid or missing remote values always fall back to the bundled values.
local content = require("src.data.content")
local arena_maps = require("src.data.arena_maps")

local M = {}

local STAT_FIELDS = {
  hp = "maxHp",
  attack = "attack",
  magic = "magicPower",
  attack_speed = "attackSpeed",
  armor = "armor",
  resistance = "resistance",
  range = "range",
  move_speed = "moveSpeed",
}

local GLOBAL_DEFAULTS = {
  player_hp = 1,
  player_damage = 1,
  player_attack_speed = 1,
  player_defense = 1,
  enemy_hp = 1,
  enemy_damage = 1,
  enemy_attack_speed = 1,
  enemy_defense = 1,
  wave_difficulty = 1,
  gold_rewards = 1,
}

local COMBAT_DEFAULTS = {
  armor_effectiveness = 1,
  critical_damage = 1,
  healing = 1,
  player_damage_output = 1,
  enemy_damage_output = 1,
  ability_damage = 1,
}

local function deep_copy(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for key, child in pairs(value) do out[key] = deep_copy(child) end
  return out
end

local function copy_stats(source)
  local out = {}
  for id, def in pairs(source or {}) do
    out[id] = deep_copy((def and def.stats) or {})
  end
  return out
end

local function copy_evolutions(source)
  local out = {}
  for id, def in pairs(source or {}) do
    out[id] = deep_copy((def and def.bonus) or {})
  end
  return out
end

local function copy_arenas(source)
  local out = {}
  for id, map in pairs(source or {}) do
    out[id] = {
      name = map.name,
      short = map.short,
      rule = map.rule,
      startWave = map.startWave,
      baseScale = map.baseScale,
      bossId = map.bossId,
      enemies = deep_copy(map.enemies or {}),
      nodes = deep_copy(map.nodes or {}),
    }
  end
  return out
end

local BASE = {
  units = copy_stats(content.UNITS),
  enemies = copy_stats(content.ENEMIES),
  bosses = copy_stats(content.BOSSES),
  evolutions = copy_evolutions(content.EVOLUTIONS),
  arenas = copy_arenas(arena_maps.MAPS),
}

local active = {
  enabled = false,
  version = 0,
  global = {},
  combat = {},
  units = {},
  enemies = {},
  bosses = {},
  evolutions = {},
  arenas = {},
}

local function multiplier(value, fallback)
  local n = tonumber(value)
  if not n or n ~= n or n < 0.5 or n > 2.0 then return fallback or 1 end
  return n
end

local function rounded(value, key)
  if key == "attackSpeed" or key == "range" or key == "moveSpeed" then
    return math.max(0.1, math.floor(value * 1000 + 0.5) / 1000)
  end
  if key == "critChance" or key == "critDamage" or key == "lifesteal" or key == "energyGain" or key == "dodge" then
    return math.max(0, math.floor(value * 1000 + 0.5) / 1000)
  end
  return math.max(1, math.floor(value + 0.5))
end

local function restore_stats(target, base)
  for id, def in pairs(target or {}) do
    if def and def.stats and base[id] then
      for key in pairs(def.stats) do
        if base[id][key] == nil then def.stats[key] = nil end
      end
      for key, value in pairs(base[id]) do def.stats[key] = value end
    end
  end
end

local function restore_evolutions()
  for id, evolution in pairs(content.EVOLUTIONS or {}) do
    local base = BASE.evolutions[id]
    if base then evolution.bonus = deep_copy(base) end
  end
end

local function apply_evolutions(overrides)
  for id, evolution in pairs(content.EVOLUTIONS or {}) do
    local base = BASE.evolutions[id]
    local item = type(overrides) == "table" and overrides[id] or nil
    if base and type(item) == "table" and type(evolution.bonus) == "table" then
      for key, value in pairs(base) do
        local mult = multiplier(item[key], 1)
        evolution.bonus[key] = rounded(value * mult, key)
      end
    end
  end
end

local function restore_arenas()
  for id, map in pairs(arena_maps.MAPS or {}) do
    local base = BASE.arenas[id]
    if base then
      map.name = base.name
      map.short = base.short
      map.rule = base.rule
      map.startWave = base.startWave
      map.baseScale = base.baseScale
      map.bossId = base.bossId
      map.enemies = deep_copy(base.enemies)
      map.nodes = deep_copy(base.nodes)
    end
  end
end

local function apply_group(target, base, overrides, hp_global, damage_global, speed_global, defense_global)
  for id, def in pairs(target or {}) do
    local original = base[id]
    if def and def.stats and original then
      local item = (type(overrides) == "table" and overrides[id]) or {}
      for public_key, field in pairs(STAT_FIELDS) do
        local base_value = tonumber(original[field])
        if base_value then
          local global_mult = 1
          if public_key == "hp" then global_mult = hp_global
          elseif public_key == "attack" or public_key == "magic" then global_mult = damage_global
          elseif public_key == "attack_speed" then global_mult = speed_global
          elseif public_key == "armor" or public_key == "resistance" then global_mult = defense_global
          end
          local item_mult = multiplier(item[public_key], 1)
          def.stats[field] = rounded(base_value * global_mult * item_mult, field)
        end
      end
    end
  end
end

local function apply_arena_overrides(overrides)
  for id, map in pairs(arena_maps.MAPS or {}) do
    local base = BASE.arenas[id]
    local item = type(overrides) == "table" and overrides[id] or nil
    if base and type(item) == "table" then
      map.name = type(item.name) == "string" and item.name or base.name
      map.short = type(item.short) == "string" and item.short or base.short
      map.rule = type(item.rule) == "string" and item.rule or base.rule
      map.startWave = math.max(1, math.min(30, math.floor(tonumber(item.start_wave) or base.startWave)))
      map.baseScale = base.baseScale * multiplier(item.enemy_scale, 1)
      map.bossId = type(item.boss_id) == "string" and item.boss_id or base.bossId
      if type(item.enemies) == "table" and #item.enemies >= 1 then
        map.enemies = deep_copy(item.enemies)
      end
      if type(item.nodes) == "table" then
        local next_nodes = deep_copy(base.nodes)
        local valid = true
        local by_id = {}
        for _, node in ipairs(next_nodes) do by_id[node.id] = node end
        local count = 0
        for node_id, change in pairs(item.nodes) do
          count = count + 1
          local target = by_id[node_id]
          if not target or type(change) ~= "table" then
            valid = false
            break
          end
          if type(change.x) == "number" then target.x = math.max(5, math.min(95, change.x)) end
          if type(change.y) == "number" then target.y = math.max(5, math.min(95, change.y)) end
          if type(change.name) == "string" then target.name = change.name end
          if type(change.reward) == "string" then target.reward = change.reward end
          if type(change.type) == "string" then target.type = change.type end
          if type(change.next) == "table" then target.next = deep_copy(change.next) end
          if type(change.boss_id) == "string" and change.boss_id ~= "" then target.bossId = change.boss_id end
          if change.boss_id == "" then target.bossId = nil end
        end
        if valid and count == #base.nodes then map.nodes = next_nodes end
      end
    end
  end
end

function M.apply(config, version)
  local input = type(config) == "table" and config or {}
  local enabled = input.enabled ~= false
  local global_input = type(input.global) == "table" and input.global or {}
  local combat_input = type(input.combat) == "table" and input.combat or {}
  local global, combat = {}, {}
  for key, fallback in pairs(GLOBAL_DEFAULTS) do
    global[key] = multiplier(global_input[key], fallback)
  end
  for key, fallback in pairs(COMBAT_DEFAULTS) do
    combat[key] = multiplier(combat_input[key], fallback)
  end

  local next_state = {
    enabled = enabled,
    version = tonumber(version or input.version) or 0,
    global = global,
    combat = combat,
    units = type(input.units) == "table" and input.units or {},
    enemies = type(input.enemies) == "table" and input.enemies or {},
    bosses = type(input.bosses) == "table" and input.bosses or {},
    evolutions = type(input.evolutions) == "table" and input.evolutions or {},
    arenas = type(input.arenas) == "table" and input.arenas or {},
  }

  restore_stats(content.UNITS, BASE.units)
  restore_stats(content.ENEMIES, BASE.enemies)
  restore_stats(content.BOSSES, BASE.bosses)
  restore_evolutions()
  restore_arenas()

  if enabled then
    apply_group(content.UNITS, BASE.units, next_state.units,
      global.player_hp, global.player_damage, global.player_attack_speed, global.player_defense)
    apply_group(content.ENEMIES, BASE.enemies, next_state.enemies,
      global.enemy_hp, global.enemy_damage, global.enemy_attack_speed, global.enemy_defense)
    apply_group(content.BOSSES, BASE.bosses, next_state.bosses,
      global.enemy_hp, global.enemy_damage, global.enemy_attack_speed, global.enemy_defense)
    apply_evolutions(next_state.evolutions)
    apply_arena_overrides(next_state.arenas)
  end

  active = next_state
  return true
end

function M.scale_wave(wave)
  if type(wave) ~= "table" then return wave end
  local result = deep_copy(wave)
  if not active.enabled then return result end
  local global = active.global or {}
  local arena = active.arenas and active.arenas[result.biome] or {}
  local enemy_scale = result.isMapNode and 1 or multiplier(arena.enemy_scale, 1)
  local gold_scale = multiplier(arena.gold_reward, 1)
  if result.scale ~= nil then
    result.scale = tonumber(result.scale) * multiplier(global.wave_difficulty, 1) * enemy_scale
  end
  if result.goldReward ~= nil then
    result.goldReward = math.max(0, math.floor(tonumber(result.goldReward) *
      multiplier(global.gold_rewards, 1) * gold_scale + 0.5))
  end
  return result
end

function M.get_combat_modifiers()
  local source = active.combat or {}
  local result = {}
  for key, fallback in pairs(COMBAT_DEFAULTS) do
    result[key] = active.enabled and multiplier(source[key], fallback) or 1
  end
  return result
end

function M.get_status()
  return {
    enabled = active.enabled,
    version = active.version,
    loaded = active.version > 0,
  }
end

return M
