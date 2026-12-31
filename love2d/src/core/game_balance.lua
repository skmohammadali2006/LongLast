-- LongLast remote balance configuration.
-- Public config is fetched over TLS and validated server-side before reaching this module.
-- Bundled values remain the fallback when the network is unavailable or remote controls are disabled.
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

local function copy_stats(source)
  local out = {}
  for id, def in pairs(source or {}) do
    out[id] = {}
    for key, value in pairs((def and def.stats) or {}) do
      out[id][key] = value
    end
  end
  return out
end

local function copy_map_scales(source)
  local out = {}
  for id, map in pairs(source or {}) do out[id] = tonumber(map.baseScale) or 1 end
  return out
end

local BASE = {
  units = copy_stats(content.UNITS),
  enemies = copy_stats(content.ENEMIES),
  bosses = copy_stats(content.BOSSES),
  arenas = copy_map_scales(arena_maps.MAPS),
}

local active = {
  enabled = false,
  version = 0,
  global = {},
  units = {},
  enemies = {},
  bosses = {},
  arenas = {},
}

local function multiplier(value, fallback)
  local n = tonumber(value)
  if not n or n ~= n or n < 0.5 or n > 2.0 then return fallback or 1 end
  return n
end

local function rounded(value, key)
  if key == "attackSpeed" or key == "range" or key == "moveSpeed" then
    return math.max(0.1, value)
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

function M.apply(config, version)
  local input = type(config) == "table" and config or {}
  local enabled = input.enabled ~= false
  local global_input = type(input.global) == "table" and input.global or {}
  local global = {}
  for key, fallback in pairs(GLOBAL_DEFAULTS) do
    global[key] = multiplier(global_input[key], fallback)
  end

  local next_state = {
    enabled = enabled,
    version = tonumber(version or input.version) or 0,
    global = global,
    units = type(input.units) == "table" and input.units or {},
    enemies = type(input.enemies) == "table" and input.enemies or {},
    bosses = type(input.bosses) == "table" and input.bosses or {},
    arenas = type(input.arenas) == "table" and input.arenas or {},
  }

  restore_stats(content.UNITS, BASE.units)
  restore_stats(content.ENEMIES, BASE.enemies)
  restore_stats(content.BOSSES, BASE.bosses)
  for id, map in pairs(arena_maps.MAPS or {}) do
    if BASE.arenas[id] then map.baseScale = BASE.arenas[id] end
  end

  if enabled then
    apply_group(content.UNITS, BASE.units, next_state.units,
      global.player_hp, global.player_damage, global.player_attack_speed, global.player_defense)
    apply_group(content.ENEMIES, BASE.enemies, next_state.enemies,
      global.enemy_hp, global.enemy_damage, global.enemy_attack_speed, global.enemy_defense)
    apply_group(content.BOSSES, BASE.bosses, next_state.bosses,
      global.enemy_hp, global.enemy_damage, global.enemy_attack_speed, global.enemy_defense)

    for id, map in pairs(arena_maps.MAPS or {}) do
      local override = next_state.arenas[id]
      if type(override) == "table" then
        map.baseScale = BASE.arenas[id] * multiplier(override.enemy_scale, 1)
      end
    end
  end

  active = next_state
  return true
end

function M.scale_wave(wave)
  if type(wave) ~= "table" then return wave end
  local result = {}
  for key, value in pairs(wave) do result[key] = value end
  if not active.enabled then return result end

  local global = active.global or {}
  local arena = active.arenas and active.arenas[result.biome] or {}
  local enemy_scale = multiplier(arena.enemy_scale, 1)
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

function M.get_status()
  return {
    enabled = active.enabled,
    version = active.version,
    loaded = active.version > 0,
  }
end

return M
