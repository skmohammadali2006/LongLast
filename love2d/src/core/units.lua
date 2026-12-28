-- Unit Factory, Effective Stats, 4-Mode Absorb (with preview), Evolution, Traits & Bonds
local content = require("src.data.content")
local items = require("src.data.items")
local meta = require("src.data.meta")

local M = {}
local uid_counter = 1

function M.sync_uid_counter(units)
  local max_n = uid_counter
  for _, u in ipairs(units or {}) do
    local n = tonumber(tostring(u.uid or ""):match("(%d+)$"))
    if n and n >= max_n then max_n = n + 1 end
  end
  uid_counter = max_n
end

function M.create_unit(base_id, row, col, opts)
  opts = opts or {}
  local def = content.UNITS[base_id] or content.UNITS.vanguard
  local uid = "u_" .. tostring(uid_counter)
  uid_counter = uid_counter + 1
  local adv = opts.advanced and true or false
  return {
    uid = uid,
    baseId = def.id,
    name = def.name,
    family = def.family,
    role = def.role,
    rarity = def.rarity,
    row = row or 1,
    col = col or def.preferredCol,
    stars = 1,
    advanced = adv,
    trait = opts.trait or nil,
    element = opts.element or nil,
    evolutionId = nil,
    readyToEvolve = false,
    locked = false,
    equipmentId = opts.equipmentId or nil,
    imprints = {},
    imprintSlots = adv and 2 or 1,
    absorbCount = 0,
    fightsTogether = 0,
    bonusStats = { maxHp = 0, attack = 0, magicPower = 0, attackSpeed = 0, armor = 0, resistance = 0, critChance = 0, critDamage = 0, lifesteal = 0, dodge = 0, range = 0, moveSpeed = 0 },
    currentHp = def.stats.maxHp,
  }
end

function M.roll_trait(rng)
  return rng:pick(items.TRAITS)
end

function M.roll_element(rng)
  return rng:pick(items.ELEMENTS)
end

function M.roll_imprint(rng, existing)
  local has = {}
  for _, id in ipairs(existing or {}) do has[id] = true end
  local pool = {}
  for _, im in ipairs(items.IMPRINTS) do
    if not has[im.id] then
      pool[#pool + 1] = { id = im.id, weight = im.weight }
    end
  end
  if #pool == 0 then return items.IMPRINTS[1] end
  local chosen = rng:weighted(pool)
  for _, im in ipairs(items.IMPRINTS) do
    if im.id == chosen then return im end
  end
  return items.IMPRINTS[1]
end

local function add_map(dst, src)
  if not src then return end
  for k, v in pairs(src) do
    dst[k] = (dst[k] or 0) + v
  end
end

function M.compute_effective_stats(unit, relics, opts)
  opts = opts or {}
  local def = content.UNITS[unit.baseId] or content.UNITS.vanguard
  local s = {
    maxHp = def.stats.maxHp, attack = def.stats.attack, magicPower = def.stats.magicPower,
    attackSpeed = def.stats.attackSpeed, armor = def.stats.armor, resistance = def.stats.resistance,
    critChance = def.stats.critChance, critDamage = def.stats.critDamage,
    range = def.stats.range, moveSpeed = def.stats.moveSpeed,
    lifesteal = 0, dodge = 0, energyGain = 0,
  }

  -- Star scaling
  local star_mult = 1 + ((unit.stars or 1) - 1) * 0.22
  s.maxHp = math.floor(s.maxHp * star_mult + 0.5)
  s.attack = math.floor(s.attack * star_mult + 0.5)
  s.magicPower = math.floor(s.magicPower * star_mult + 0.5)

  -- Advanced bonus (+12% core stats + extra imprint slot)
  if unit.advanced then
    s.maxHp = math.floor(s.maxHp * 1.12 + 0.5)
    s.attack = math.floor(s.attack * 1.12 + 0.5)
    s.magicPower = math.floor(s.magicPower * 1.12 + 0.5)
  end

  if unit.evolutionId and content.EVOLUTIONS[unit.evolutionId] then
    add_map(s, content.EVOLUTIONS[unit.evolutionId].bonus)
  end

  add_map(s, unit.bonusStats)

  if unit.equipmentId and items.EQUIPMENT[unit.equipmentId] then
    add_map(s, items.EQUIPMENT[unit.equipmentId].stats)
  end

  for _, im_id in ipairs(unit.imprints or {}) do
    for _, im in ipairs(items.IMPRINTS) do
      if im.id == im_id then add_map(s, im.stats) end
    end
  end

  local relic_set = {}
  for _, rid in ipairs(relics or {}) do relic_set[rid] = true end
  if relic_set.whetstone then s.attack = s.attack + 6 end
  if relic_set.iron_plate then s.armor = s.armor + 8 end
  if relic_set.ember_sigil then s.critChance = s.critChance + 0.08 end
  if relic_set.lifeblood_vial then s.maxHp = s.maxHp + 30 end
  if relic_set.eagle_lens and (def.role == "ranged" or def.role == "mage") then
    s.range = s.range + 0.6
    s.critDamage = s.critDamage + 0.10
  end

  -- Greedy trait preview bonus
  if unit.trait == "greedy" and opts.gold then
    local gbonus = math.min(0.25, math.floor(opts.gold / 12) * 0.01)
    s.attack = math.floor(s.attack * (1 + gbonus) + 0.5)
  end

  s.critChance = math.min(0.85, s.critChance)
  s.dodge = math.min(0.55, s.dodge)
  s.attackSpeed = math.max(0.35, s.attackSpeed)
  return s
end

function M.get_unit_ability(unit)
  if unit.evolutionId and content.EVOLUTIONS[unit.evolutionId] then
    return content.EVOLUTIONS[unit.evolutionId].ability
  end
  return (content.UNITS[unit.baseId] or content.UNITS.vanguard).ability
end

function M.get_unit_color(unit)
  if unit.evolutionId and content.EVOLUTIONS[unit.evolutionId] then
    return content.EVOLUTIONS[unit.evolutionId].color
  end
  return (content.UNITS[unit.baseId] or content.UNITS.vanguard).color
end

function M.preview_absorb(target, fodder, has_forge)
  if not target or not fodder then return { ok = false, reason = "Select two units." } end
  if target.uid == fodder.uid then return { ok = false, reason = "Cannot absorb self." } end
  if fodder.locked then return { ok = false, reason = fodder.name .. " is locked." } end

  local fdef = content.UNITS[fodder.baseId] or content.UNITS.vanguard
  local mult = has_forge and 1.25 or 1.0
  local gain = {
    maxHp = math.floor(fdef.stats.maxHp * 0.24 * mult + 0.5),
    attack = math.floor(math.max(4, fdef.stats.attack * 0.28) * mult + 0.5),
    magicPower = math.floor(fdef.stats.magicPower * 0.24 * mult + 0.5),
    armor = math.floor(math.max(1, fdef.stats.armor * 0.20) * mult + 0.5),
  }
  return {
    ok = true,
    gain = gain,
    losesName = fodder.name,
    losesEquip = fodder.equipmentId,
    unlocksEvo = not target.evolutionId and not target.readyToEvolve,
    freeImprintSlots = math.max(0, (target.imprintSlots or 1) - #(target.imprints or {})),
  }
end

function M.apply_absorb(target, fodder, has_forge, inv_equipment, rng, mode)
  local prev = M.preview_absorb(target, fodder, has_forge)
  if not prev.ok then return prev end
  mode = mode or "imprint"

  local stat_mult = (mode == "stats") and 1.55 or 1.0
  target.bonusStats.maxHp = target.bonusStats.maxHp + math.floor(prev.gain.maxHp * stat_mult + 0.5)
  target.bonusStats.attack = target.bonusStats.attack + math.floor(prev.gain.attack * stat_mult + 0.5)
  target.bonusStats.magicPower = target.bonusStats.magicPower + math.floor(prev.gain.magicPower * stat_mult + 0.5)
  target.bonusStats.armor = target.bonusStats.armor + math.floor(prev.gain.armor * stat_mult + 0.5)

  target.absorbCount = (target.absorbCount or 0) + 1
  if target.stars < 3 then target.stars = target.stars + 1 end
  if fodder.equipmentId and inv_equipment then
    inv_equipment[#inv_equipment + 1] = fodder.equipmentId
  end

  local res = { ok = true, gain = prev.gain, mode = mode }
  if mode == "imprint" then
    if #(target.imprints or {}) < (target.imprintSlots or 1) then
      local im = M.roll_imprint(rng, target.imprints)
      target.imprints[#target.imprints + 1] = im.id
      res.imprint = im
    else
      target.bonusStats.attack = target.bonusStats.attack + 6
      target.bonusStats.maxHp = target.bonusStats.maxHp + 20
      res.overflowBonus = true
    end
  elseif mode == "element" then
    local el = M.roll_element(rng)
    target.element = el.id
    res.element = el
  elseif mode == "evolve" then
    if not target.evolutionId then target.readyToEvolve = true end
  end

  if target.absorbCount >= 2 and not target.evolutionId then
    target.readyToEvolve = true
  end

  return res
end

function M.evolve_unit(unit, evo_id, relics)
  local evo = content.EVOLUTIONS[evo_id]
  if not evo or evo.baseId ~= unit.baseId then
    return { ok = false, reason = "Invalid evolution branch." }
  end
  unit.evolutionId = evo.id
  unit.name = evo.name
  unit.readyToEvolve = false
  unit.currentHp = M.compute_effective_stats(unit, relics).maxHp
  return { ok = true, evolution = evo }
end

function M.compute_active_bonds(units)
  local active = {}
  local seen = {}
  for _, bond in ipairs(meta.BONDS) do
    for i = 1, #units do
      local a = units[i]
      if a.family == bond.famA then
        for j = 1, #units do
          if i ~= j then
            local b = units[j]
            if b.family == bond.famB then
              local key = bond.id
              if not seen[key] then
                seen[key] = true
                active[#active + 1] = { bond = bond, a = a, b = b }
              end
            end
          end
        end
      end
    end
  end
  return active
end

return M
