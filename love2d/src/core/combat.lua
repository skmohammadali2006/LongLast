-- Deterministic Fixed-Timestep (DT=0.05s) 5x3 Tactical Auto-Battler Engine
-- Supports: 4 Biome Rules, 10 Cores, 6 Traits, 3 Elements, 6 Orders, 6 Bonds, 6 Destiny Mods,
--           8 Enemy Archetypes, 5 Bosses (Phase 1/2 telegraphs), Equipment & Relics.
local content = require("src.data.content")
local items = require("src.data.items")
local units_mod = require("src.core.units")
local game_balance = require("src.core.game_balance")

local M = {}
M.DT = 0.05

local function dist(a, b)
  return math.hypot and math.hypot(a.x - b.x, a.y - b.y) or math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

function M.compute_unit_power(u)
  if not u then return 0 end
  local hp = math.max(0, tonumber(u.maxHp) or 0)
  local off = math.max(tonumber(u.attack) or 0, tonumber(u.magicPower) or 0)
  local def = (tonumber(u.armor) or 0) + (tonumber(u.resistance or u.resist) or 0)
  local spd = math.max(0.25, tonumber(u.attackSpeed) or 1)
  local crit = math.max(0, math.min(1, tonumber(u.critChance) or 0))
  return math.floor(hp * 0.30 + off * 4.6 + def * 2.2 + spd * 36 + crit * 130 + 0.5)
end

function M.compute_army_power(list)
  local sum = 0
  for i = 1, #(list or {}) do
    local u = list[i]
    if u and u.alive ~= false then
      sum = sum + M.compute_unit_power(u)
    end
  end
  return sum
end

-- Real-time wave opposition power matching exact enemy/boss stats, scale & compounding level curve!
function M.compute_wave_power(wave_def, opts)
  opts = opts or {}
  local w_num = math.max(1, tonumber(wave_def and wave_def.wave) or 1)
  local level_comp = 1.05 ^ math.max(0, w_num - 1)
  local foe_mult = (wave_def and wave_def.scale or 1.0) * level_comp * (1 + ((opts.overclockDebt or 0) + (opts.fateDebt or 0)) * (opts.debtScale or 1.0))
  local total = 0
  for _, sp in ipairs((wave_def and wave_def.spawns) or {}) do
    local is_boss = sp.isBoss and true or false
    local def = is_boss and (content.BOSSES[sp.id] or content.BOSSES.gatebreaker) or (content.ENEMIES[sp.id] or content.ENEMIES.swarmer)
    local hp_pace = is_boss and 2.1 or 1.65
    local hp_mult = is_boss and math.max(1.0, 0.55 + foe_mult * 0.45) or foe_mult
    local atk_mult = is_boss and math.max(1.0, 0.62 + foe_mult * 0.38) or math.max(1.0, 0.55 + foe_mult * 0.52)
    local tier_def = math.min(35, math.floor(math.max(0, foe_mult - 1) * 4))
    total = total + M.compute_unit_power({
      maxHp = math.floor(def.stats.maxHp * hp_mult * hp_pace),
      attack = math.floor(def.stats.attack * atk_mult),
      magicPower = math.floor((def.stats.magicPower or 0) * atk_mult),
      attackSpeed = math.max(0.32, def.stats.attackSpeed * 0.80),
      armor = def.stats.armor + tier_def,
      resistance = def.stats.resistance + tier_def,
      critChance = 0.05,
    })
  end
  return total
end

local function has_item(list, id)
  for i = 1, #(list or {}) do if list[i] == id then return true end end
  return false
end

local function build_bond_map(units)
  local map = {}
  local active = units_mod.compute_active_bonds(units)
  for _, entry in ipairs(active) do
    local id = entry.bond.id
    map[entry.a.uid] = map[entry.a.uid] or {}
    map[entry.b.uid] = map[entry.b.uid] or {}
    map[entry.a.uid][id] = true
    map[entry.b.uid][id] = true
  end
  return map, active
end

function M.create_combat_sim(units, wave_def, relics, rng, opts)
  opts = opts or {}
  local cores = opts.cores or {}
  local balance = game_balance.get_combat_modifiers()
  local meta_unlocks = opts.metaUnlocks or {}
  local has_might = has_item(meta_unlocks, "combat_might")
  local has_iron  = has_item(meta_unlocks, "combat_iron")
  local has_crit  = has_item(meta_unlocks, "combat_crit")
  local has_surge = has_item(meta_unlocks, "combat_surge")
  local active_skills = {}
  if has_might then active_skills[#active_skills + 1] = "+15% ATK/MAG" end
  if has_iron then active_skills[#active_skills + 1] = "+15% HP/+10 ARM" end
  if has_crit then active_skills[#active_skills + 1] = "+10% Crit/+25% DMG" end
  if has_surge then active_skills[#active_skills + 1] = "50% Surge/+30% Charge" end
  local eq_sw = opts.equippedSword
  local sw_atk = eq_sw and (tonumber(eq_sw.atk) or 0) or 0
  local sw_mag = eq_sw and (tonumber(eq_sw.mag) or 0) or 0
  local sw_spd = eq_sw and (tonumber(eq_sw.spd) or 0) or 0
  local sw_crit = eq_sw and (tonumber(eq_sw.crit) or 0) or 0
  local sw_burn = eq_sw and (tonumber(eq_sw.burn) or 0) or 0
  local biome_id = wave_def.biome or "ancient_forest"
  local biome = content.BIOMES[biome_id] or content.BIOMES.ancient_forest
  local destiny = opts.destinyMod
  local debt_scale = has_item(relics, "debt_seal") and 0.55 or 1.0
  local wave_num_c = math.max(1, tonumber(wave_def.wave) or 1)
  local level_comp = 1.05 ^ math.max(0, wave_num_c - 1)
  local foe_mult = (wave_def.scale or 1.0) * level_comp * (1 + ((opts.overclockDebt or 0) + (opts.fateDebt or 0)) * debt_scale)
  local bond_map, active_bonds = build_bond_map(units)

  local allies = {}
  local occupied = {}
  local next_uid = 1
  local function place_free(pref_col, pref_row)
    local c = math.max(0, math.min(2, math.floor((pref_col or 1) + 0.5)))
    local r = math.max(0, math.min(2, math.floor((pref_row or 1) + 0.5)))
    if not occupied[c .. ":" .. r] then occupied[c .. ":" .. r] = true; return c, r end
    for _, cc in ipairs({ 2, 1, 0 }) do
      for _, rr in ipairs({ 1, 0, 2 }) do
        if not occupied[cc .. ":" .. rr] then occupied[cc .. ":" .. rr] = true; return cc, rr end
      end
    end
    return c, r
  end
  for _, u in ipairs(units) do
    local spawn_x, spawn_y = place_free(u.col, u.row)
    local eff = units_mod.compute_effective_stats(u, relics, { gold = opts.gold or 0 })
    local b = bond_map[u.uid] or {}
    local start_shield = has_item(relics, "ward_bell") and 40 or 0
    if b.guardian_bond then eff.maxHp = math.floor(eff.maxHp * 1.12); eff.armor = eff.armor + 8 end
    if b.hunter_bond then eff.critChance = eff.critChance + 0.12; eff.attackSpeed = eff.attackSpeed + 0.15 end
    if b.arcane_bond then eff.magicPower = eff.magicPower + 16; eff.energyGain = eff.energyGain + 0.20 end
    if b.ironwall_bond then eff.armor = eff.armor + 14; start_shield = start_shield + 40 end
    if b.pack_bond then eff.attack = math.floor(eff.attack * 1.15); eff.attackSpeed = eff.attackSpeed * 1.12 end
    if b.storm_bond then eff.attack = math.floor(eff.attack * 1.14); eff.magicPower = math.floor(eff.magicPower * 1.14) end

    if has_item(cores, "nature_core") and (u.baseId == "wisp" or u.baseId == "alchemist") then
      eff.magicPower = math.floor(eff.magicPower * 1.20)
    end
    if has_item(cores, "pack_core") and (u.family == "beast" or u.family == "warrior") then
      eff.attackSpeed = eff.attackSpeed * 1.10
    end
    if has_item(cores, "chaos_core") then eff.critDamage = eff.critDamage + 0.10 end

    if destiny == "glass_cannon" then
      eff.attack = math.floor(eff.attack * 1.45)
      eff.magicPower = math.floor(eff.magicPower * 1.45)
      eff.maxHp = math.max(50, math.floor(eff.maxHp * 0.75))
    elseif destiny == "eagle_eye" and (u.role == "ranged" or u.role == "mage") then
      eff.range = eff.range + 1.2
      eff.critChance = eff.critChance + 0.12
    elseif destiny == "iron_tide" then
      eff.armor = eff.armor + 22
      start_shield = start_shield + 60
    end

    if has_might then
      eff.attack = math.floor(eff.attack * 1.15)
      eff.magicPower = math.floor(eff.magicPower * 1.15)
    end
    if has_iron then
      eff.maxHp = math.floor(eff.maxHp * 1.15)
      eff.armor = eff.armor + 10
    end
    if has_crit then
      eff.critChance = eff.critChance + 0.10
      eff.critDamage = eff.critDamage + 0.25
    end
    -- Equipped Store Sword bonus!
    if sw_atk > 0 then eff.attack = eff.attack + sw_atk end
    if sw_mag > 0 then eff.magicPower = eff.magicPower + sw_mag end
    if sw_spd > 0 then eff.attackSpeed = eff.attackSpeed * (1 + sw_spd) end
    if sw_crit > 0 then eff.critChance = eff.critChance + sw_crit end

    local start_hp = math.min(eff.maxHp, math.max(20, u.currentHp or eff.maxHp))
    if has_item(cores, "blood_core") then start_hp = math.max(15, math.floor(start_hp * 0.92)) end
    -- Deeper tactical pacing: beefier combat HP + calmer attack cadence so fights feel epic!
    local ally_max_hp = math.floor(eff.maxHp * 1.65)
    local ally_hp = math.floor(start_hp * 1.65)

    local eq = u.equipmentId and items.EQUIPMENT[u.equipmentId] or nil
    allies[#allies + 1] = {
      uid = u.uid, team = "ally", baseId = u.baseId, evolutionId = u.evolutionId,
      name = u.name, role = u.role, family = u.family,
      x = spawn_x, y = spawn_y, homeX = spawn_x, homeY = spawn_y,
      maxHp = ally_max_hp, hp = ally_hp, shield = start_shield,
      attack = eff.attack, magicPower = eff.magicPower, attackSpeed = math.max(0.32, eff.attackSpeed * 0.80),
      armor = eff.armor, resistance = eff.resistance,
      critChance = math.min(0.90, eff.critChance), critDamage = eff.critDamage,
      range = eff.range, moveSpeed = eff.moveSpeed,
      lifesteal = eff.lifesteal or 0, dodge = eff.dodge or 0, energyGain = (eff.energyGain or 0) + (has_surge and 0.30 or 0),
      trait = u.trait, element = u.element, equipEffect = eq and eq.effect or nil,
      ability = units_mod.get_unit_ability(u),
      energy = has_surge and math.floor((units_mod.get_unit_ability(u).energyCost or 100) * 0.5) or 0,
      energyMax = units_mod.get_unit_ability(u).energyCost or 100,
      cd = 0.25 + (next_uid % 3) * 0.08, alive = true, flashTimer = 0,
      unstableMult = 1.0, kills = 0, damageDealt = 0, healingDone = 0,
      statuses = { burnTimer = 0, poisonStacks = 0, chillTimer = 0, silenceTimer = 0 },
    }
    next_uid = next_uid + 1
  end

  local enemies = {}
  local e_uid = 1
  local e_occupied = {}
  local function place_enemy_free(pref_col, pref_row)
    local r = math.max(0, math.min(2, math.floor((pref_row or 1) + 0.5)))
    local c = math.max(2.9, math.min(4.5, tonumber(pref_col) or 4.0))
    local key = string.format("%d:%.1f", r, c)
    if not e_occupied[key] then e_occupied[key] = true; return c, r end
    for _, dc in ipairs({ -0.55, -1.0, 0.35, -0.3 }) do
      local nc = math.max(2.8, math.min(4.55, c + dc))
      local nk = string.format("%d:%.1f", r, nc)
      if not e_occupied[nk] then e_occupied[nk] = true; return nc, r end
    end
    for _, nr in ipairs({ 0, 1, 2 }) do
      for _, nc in ipairs({ 4.2, 3.6, 3.1 }) do
        local nk = string.format("%d:%.1f", nr, nc)
        if not e_occupied[nk] then e_occupied[nk] = true; return nc, nr end
      end
    end
    return c, r
  end
  local function spawn_enemy(def_id, row, col, is_boss, custom_mult)
    local mult = custom_mult or foe_mult
    local def = is_boss and (content.BOSSES[def_id] or content.BOSSES.gatebreaker) or (content.ENEMIES[def_id] or content.ENEMIES.swarmer)
    local sc, sr = place_enemy_free(col, row)
    local hp_pace = is_boss and 2.1 or 1.65
    local hp_mult = is_boss and math.max(1.0, 0.55 + mult * 0.45) or mult
    local atk_mult = is_boss and math.max(1.0, 0.62 + mult * 0.38) or math.max(1.0, 0.55 + mult * 0.52)
    local tier_def = math.min(35, math.floor(math.max(0, mult - 1) * 4))
    local hp = math.floor(def.stats.maxHp * hp_mult * hp_pace)
    enemies[#enemies + 1] = {
      uid = "e_" .. tostring(e_uid), team = "enemy", enemyId = def.id,
      name = def.name, archetype = is_boss and "boss" or def.archetype,
      isBoss = is_boss and true or false, isNewVillain = def.isNew and true or false, mechanic = def.mechanic,
      x = sc, y = sr, homeX = sc, homeY = sr,
      maxHp = hp, hp = hp, shield = 0,
      attack = math.floor(def.stats.attack * atk_mult),
      magicPower = math.floor((def.stats.magicPower or 0) * atk_mult),
      attackSpeed = math.max(0.32, def.stats.attackSpeed * 0.80), armor = def.stats.armor + tier_def, resistance = def.stats.resistance + tier_def,
      critChance = 0.05, critDamage = 1.45, range = def.stats.range, moveSpeed = def.stats.moveSpeed,
      cd = 0.45 + (e_uid % 3) * 0.12, alive = true, flashTimer = 0,
      phase = 1, specialTimer = 4.5, telegraphActive = false, telegraphTimer = 0, telegraphRows = {},
      summonCount = 0,
      statuses = { burnTimer = 0, poisonStacks = 0, chillTimer = biome.effect == "chill" and 6.0 or 0, silenceTimer = 0 },
    }
    e_uid = e_uid + 1
  end

  for _, sp in ipairs(wave_def.spawns or {}) do
    spawn_enemy(sp.id, sp.row, sp.col, sp.isBoss)
  end

  -- Fate Debt Hunter spawns when player borrows 30%+ Debt!
  if ((opts.fateDebt or 0) + (opts.overclockDebt or 0)) * debt_scale >= 0.30 then
    spawn_enemy("assassin", 1, 4.3, false, foe_mult * 0.95)
  end

  -- Adaptive Opponent Power Scaling: boost classic enemies if grossly outmatched,
  -- but PRESERVE the -59% reduced power of new villains & new boss!
  local ally_power = M.compute_army_power(allies)
  local enemy_power = M.compute_army_power(enemies)
  local has_classic = false
  for _, e in ipairs(enemies) do if not e.isNewVillain then has_classic = true; break end end
  local wave_num = math.max(1, tonumber(wave_def.wave) or 1)
  local target_ratio = 0.80 + math.min(0.45, (wave_num - 1) * 0.04)
  if not wave_def.earlyArenaNerf and has_classic and ally_power > 0 and enemy_power > 0 and enemy_power < ally_power * target_ratio then
    local boost = math.min(2.6, (ally_power * target_ratio) / enemy_power)
    local atk_boost = boost ^ 0.72
    local def_add = math.min(24, math.floor((boost - 1) * 14 + 0.5))
    for _, e in ipairs(enemies) do
      if not e.isNewVillain then
        e.maxHp = math.floor(e.maxHp * boost + 0.5)
        e.hp = e.maxHp
        e.attack = math.floor(e.attack * atk_boost + 0.5)
        e.armor = (e.armor or 0) + def_add
        e.resistance = (e.resistance or 0) + def_add
      end
    end
    enemy_power = M.compute_army_power(enemies)
  end

  return {
    time = 0, done = false, outcome = nil,
    balance = balance,
    ability_damage_active = false,
    biomeId = biome_id, biomeEffect = biome.effect,
    swordColor = eq_sw and eq_sw.color or nil,
    swordBurnMult = 1 + sw_burn,
    order = opts.order or "balanced", focusEnemyUid = nil,
    allyPower = ally_power, enemyPower = enemy_power,
    surge = has_surge and 50 or 25,
    surgeMult = has_surge and 1.3 or 1.0,
    activeSkills = active_skills,
    cores = cores, relics = relics or {}, destinyMod = destiny,
    allies = allies, enemies = enemies, activeBonds = active_bonds,
    burningTiles = {}, -- list of { row, timer }
    biomeTimer = 0, dotTimer = 0, unstableTimer = 0,
    projectiles = {}, events = {},
    spawnEnemyFn = spawn_enemy,
  }
end

local function emit(sim, ev)
  sim.events[#sim.events + 1] = ev
end

local function living(list)
  local out = {}
  for i = 1, #list do if list[i].alive then out[#out + 1] = list[i] end end
  return out
end

local function calc_damage(raw, is_magic, defender, balance)
  local def_val = is_magic and (defender.resistance or 0) or (defender.armor or 0)
  local red = def_val / (def_val + 65)
  local armor_mult = tonumber(balance and balance.armor_effectiveness) or 1
  red = math.max(0, math.min(0.90, red * armor_mult))
  return math.max(1, math.floor(raw * (1 - red) + 0.5))
end

local function apply_damage(sim, attacker, defender, raw, is_magic, color, is_crit, rng)
  if not defender.alive then return 0 end
  if defender.team == "ally" and defender.dodge and defender.dodge > 0 and rng and rng:chance(defender.dodge) then
    emit(sim, { type = "text", x = defender.x, y = defender.y, text = "DODGE" })
    return 0
  end
  local balance = sim.balance or {}
  if attacker and attacker.team == "ally" then
    raw = raw * (tonumber(balance.player_damage_output) or 1)
  elseif attacker and attacker.team == "enemy" then
    raw = raw * (tonumber(balance.enemy_damage_output) or 1)
  end
  if is_crit then raw = raw * (tonumber(balance.critical_damage) or 1) end
  if sim.ability_damage_active then raw = raw * (tonumber(balance.ability_damage) or 1) end
  local dmg = calc_damage(raw, is_magic, defender, balance)
  if defender.team == "enemy" and attacker and attacker.equipEffect == "boss_slayer" and defender.isBoss then
    dmg = math.floor(dmg * 1.25)
  end
  if defender.team == "enemy" and sim.biomeEffect == "burn_tiles" and attacker and attacker.element == "fire" then
    dmg = math.floor(dmg * (sim.biomeId == "obsidian_caldera" and 1.35 or 1.25))
  end
  if defender.team == "enemy" and sim.biomeId == "sunken_sanctum" and is_magic then
    dmg = math.floor(dmg * 1.15)
  end
  if defender.team == "enemy" and sim.biomeEffect == "regen" and attacker and attacker.element == "venom" then
    dmg = math.floor(dmg * 1.25)
  end
  if defender.team == "enemy" and (sim.biomeEffect == "tailwind" or sim.biomeId == "starlight_nexus") and rng and rng:chance(sim.biomeId == "starlight_nexus" and 0.14 or 0.12) then
    dmg = math.floor(dmg * 1.45)
  end

  local left = dmg
  local absorbed_amt = 0
  if defender.shield and defender.shield > 0 then
    local absorbed = math.min(defender.shield, left)
    absorbed_amt = absorbed
    defender.shield = defender.shield - absorbed
    left = left - absorbed
  end
  defender.hp = math.max(0, defender.hp - left)
  defender.flashTimer = 0.14

  if attacker then
    attacker.damageDealt = (attacker.damageDealt or 0) + dmg
    if attacker.lifesteal and attacker.lifesteal > 0 and sim.destinyMod ~= "blood_oath" then
      local heal = math.max(1, math.floor(dmg * attacker.lifesteal * (tonumber((sim.balance or {}).healing) or 1)))
      attacker.hp = math.min(attacker.maxHp, attacker.hp + heal)
      attacker.healingDone = (attacker.healingDone or 0) + heal
    end
  end

  emit(sim, { type = "dmg", x = defender.x, y = defender.y, amount = dmg, crit = is_crit, shielded = absorbed_amt > 0, isBoss = defender.isBoss or false, color = color or { 1, 0.96, 0.72 } })

  -- Thorn Crown reflection for frontline allies
  if defender.team == "ally" and defender.homeX >= 1 and attacker and attacker.alive and not is_magic and has_item(sim.relics, "thorn_crown") then
    local ref = math.max(1, math.floor(dmg * 0.18))
    attacker.hp = math.max(0, attacker.hp - ref)
    if attacker.hp <= 0 then
      attacker.alive = false
      emit(sim, { type = "death", x = attacker.x, y = attacker.y, isBoss = attacker.isBoss or false, color = { 0.44, 0.84, 0.56 } })
    end
  end

  if defender.hp <= 0 then
    defender.alive = false
    emit(sim, { type = "death", x = defender.x, y = defender.y, isBoss = defender.isBoss or false, color = { 0.96, 0.46, 0.22 } })
    if attacker and attacker.team == "ally" and attacker.trait == "bloodthirsty" then
      attacker.kills = (attacker.kills or 0) + 1
    end
  end
  return dmg
end

local function apply_heal(sim, healer, ally, amt)
  if not ally or not ally.alive or sim.destinyMod == "blood_oath" then return end
  amt = amt * (tonumber((sim.balance or {}).healing) or 1)
  amt = math.max(1, math.floor(amt + 0.5))
  local actual = math.min(ally.maxHp - ally.hp, amt)
  if actual > 0 then
    ally.hp = ally.hp + actual
    if healer then healer.healingDone = (healer.healingDone or 0) + actual end
    emit(sim, { type = "heal", x = ally.x, y = ally.y, amount = actual })
  end
end

local function pick_target(unit, foes, sim)
  if #foes == 0 then return nil end
  if unit.team == "ally" and sim.order == "focus" and sim.focusEnemyUid then
    for _, f in ipairs(foes) do if f.uid == sim.focusEnemyUid then return f end end
  end
  if unit.team == "enemy" and unit.archetype == "assassin" then
    local back = foes[1]
    for _, f in ipairs(foes) do if f.x < back.x then back = f end end
    return back
  end
  local best = foes[1]
  local bd = dist(unit, best)
  for i = 2, #foes do
    local d = dist(unit, foes[i])
    if d < bd then best = foes[i]; bd = d end
  end
  return best
end

local function cast_ally_ability(sim, u, foes, allies, rng)
  if u.statuses.silenceTimer > 0 then return end
  sim.ability_damage_active = true
  local ab = u.ability or { id = "cleave", name = "Strike" }
  u.energy = 0
  emit(sim, { type = "ability", x = u.x, y = u.y, name = ab.name, color = { 1, 0.92, 0.48 } })

  if u.trait == "protective" then
    local injured = nil
    for _, a in ipairs(allies) do
      if a.uid ~= u.uid and (not injured or (a.hp / a.maxHp) < (injured.hp / injured.maxHp)) then injured = a end
    end
    if injured then injured.shield = injured.shield + 20 end
  end

  local id = ab.id
  local atk = u.attack * (u.unstableMult or 1)
  local mag = math.max(12, u.magicPower)
  local t = pick_target(u, foes, sim)

  if id == "bulwark" then u.shield = u.shield + 85
  elseif id == "aegis_dome" then for _, a in ipairs(allies) do a.shield = a.shield + 55 end
  elseif id == "war_howl" then for _, a in ipairs(allies) do a.shield = a.shield + 40; a.attack = math.floor(a.attack * 1.06) end
  elseif id == "mend" or id == "holy_ward" then
    local low = allies[1]
    for _, a in ipairs(allies) do if (a.hp / a.maxHp) < (low.hp / low.maxHp) then low = a end end
    if low then
      apply_heal(sim, u, low, id == "mend" and mag * 1.65 or 70)
      low.shield = low.shield + (id == "mend" and 25 or 50)
    end
  elseif id == "sanctuary" then
    for _, a in ipairs(allies) do apply_heal(sim, u, a, mag * 1.15) end
  elseif id == "miasma" then
    for i = 1, math.min(4, #foes) do foes[i].statuses.poisonStacks = foes[i].statuses.poisonStacks + 3; apply_damage(sim, u, foes[i], mag * 0.95, true, { 0.56, 0.90, 0.34 }, false, rng) end
    for _, a in ipairs(allies) do apply_heal(sim, u, a, 55) end
  elseif id == "ember_nova" or id == "meteor" or id == "blizzard" or id == "blast_pot" or id == "plague_flask" or id == "flare" then
    local count = (id == "ember_nova" or id == "blizzard" or id == "plague_flask" or id == "flare") and 3 or 4
    local is_fire_ab = (id == "ember_nova" or id == "meteor" or id == "blast_pot" or id == "flare")
    for i = 1, math.min(count, #foes) do
      local f = foes[i]
      if is_fire_ab then
        sim.projectiles[#sim.projectiles + 1] = {
          fromX = u.x, fromY = u.y, toX = f.x, toY = f.y,
          fromBoss = u.isBoss or false, toBoss = f.isBoss or false,
          life = 0.28, maxLife = 0.28, kind = "fire",
          color = { 1.0, 0.48, 0.14 },
        }
        if i == 1 then emit(sim, { type = "fire", x = u.x, y = u.y, toX = f.x, toY = f.y, fromBoss = u.isBoss or false, toBoss = f.isBoss or false }) end
      end
      apply_damage(sim, u, f, mag * 1.28, true, is_fire_ab and { 1.0, 0.62, 0.22 } or { 0.72, 0.52, 0.98 }, false, rng)
      if id == "meteor" or id == "blast_pot" or id == "flare" or id == "ember_nova" then f.statuses.burnTimer = 4.0 end
      if id == "blizzard" then f.statuses.chillTimer = 3.5 end
      if id == "plague_flask" then f.statuses.poisonStacks = f.statuses.poisonStacks + 3 end
    end
  elseif id == "soul_drain" then
    for i = 1, math.min(2, #foes) do
      local d = apply_damage(sim, u, foes[i], mag * 1.4, true, { 0.80, 0.42, 0.98 }, false, rng)
      apply_heal(sim, u, u, d * 0.45)
    end
  elseif id == "snipe" or id == "sky_dive" then
    if t then
      local back = foes[1]
      if id == "sky_dive" then for _, f in ipairs(foes) do if f.x > back.x then back = f end end else back = t end
      apply_damage(sim, u, back, atk * 2.15, false, { 1, 0.94, 0.45 }, true, rng)
    end
  elseif id == "volley" or id == "toxic_volley" or id == "barrage" then
    local shots = id == "volley" and 2 or 3
    for i = 1, shots do
      local f = foes[((i - 1) % #foes) + 1]
      if f and f.alive then
        apply_damage(sim, u, f, atk * 1.12, false, { 0.56, 0.94, 0.52 }, false, rng)
        if id == "toxic_volley" then f.statuses.poisonStacks = f.statuses.poisonStacks + 2 end
      end
    end
  elseif id == "rend" or id == "frenzy" then
    if t then
      local d = apply_damage(sim, u, t, atk * 1.55, false, { 0.96, 0.62, 0.28 }, true, rng)
      if id == "frenzy" then apply_damage(sim, u, t, atk * 1.25, false, { 0.96, 0.62, 0.28 }, false, rng) end
      apply_heal(sim, u, u, math.max(d * 0.25, u.maxHp * 0.12))
    end
  elseif id == "dawn_aegis" then
    for _, a in ipairs(allies) do a.shield = a.shield + 65 end
    for i = 1, math.min(2, #foes) do
      apply_damage(sim, u, foes[i], atk * 1.35, false, { 1.0, 0.88, 0.36 }, false, rng)
    end
  elseif id == "solar_judgment" or id == "solar_cleave" then
    local mult = (id == "solar_cleave") and 1.90 or 1.65
    for i = 1, math.min(3, #foes) do
      apply_damage(sim, u, foes[i], atk * mult, false, { 1.0, 0.82, 0.24 }, i == 1, rng)
      if id == "solar_cleave" then foes[i].statuses.burnTimer = 4.0 end
    end
    if id == "solar_judgment" then u.shield = u.shield + 65 end
  else
    -- Cleave / Whirlwind / Thorn Nova / Quake / Charge / Silence / Wyrm Breath
    local limit = (id == "cleave") and 2 or 3
    for i = 1, math.min(limit, #foes) do
      local f = foes[i]
      apply_damage(sim, u, f, atk * 1.42, false, { 0.96, 0.78, 0.34 }, false, rng)
      if id == "thorn_nova" then f.statuses.poisonStacks = f.statuses.poisonStacks + 2 end
      if id == "wyrm_breath" then f.statuses.burnTimer = 4.0 end
      if id == "silence" then f.statuses.silenceTimer = 3.5 end
    end
    if id == "rune_pulse" or id == "quake" then u.shield = u.shield + 70 end
  end
  sim.ability_damage_active = false
end

local function step_boss(sim, e, allies, dt, rng)
  if e.phase == 1 and e.hp <= e.maxHp * 0.5 then
    e.phase = 2
    emit(sim, { type = "banner", text = e.name .. " ENRAGED!" })
    e.attack = math.floor(e.attack * 1.22)
    e.attackSpeed = e.attackSpeed * 1.18
  end

  if e.telegraphActive then
    e.telegraphTimer = e.telegraphTimer - dt
    if e.telegraphTimer <= 0 then
      e.telegraphActive = false
      local row_set = {}
      for _, r in ipairs(e.telegraphRows) do row_set[r] = true end
      if e.mechanic == "burn_row" then
        for _, r in ipairs(e.telegraphRows) do
          sim.burningTiles[#sim.burningTiles + 1] = { row = r, timer = 6.0 }
        end
      end
      for _, a in ipairs(allies) do
        if row_set[math.floor(a.y + 0.5)] then
          apply_damage(sim, e, a, e.attack * 1.45, e.mechanic == "corrupt_reel", { 0.96, 0.28, 0.34 }, true, rng)
          if e.mechanic == "slam_knockback" then a.x = math.max(0, a.x - 0.85) end
        end
      end
      emit(sim, { type = "shockwave", x = e.x, y = e.y })
    end
    return
  end

  e.specialTimer = e.specialTimer - dt
  if e.specialTimer <= 0 then
    e.specialTimer = e.phase == 2 and 4.4 or 6.2
    if e.mechanic == "corrupt_reel" then
      emit(sim, { type = "corrupt_reel" })
      emit(sim, { type = "telegraph", text = "Reel Corrupted!" })
    elseif e.mechanic == "clone_ally" and #allies > 0 and #sim.enemies < 8 then
      local top = allies[1]
      for _, a in ipairs(allies) do if a.attack > top.attack then top = a end end
      sim.spawnEnemyFn("mimic", math.min(2, math.max(0, math.floor(top.y + 0.5))), 3.8, false, 0.72)
      emit(sim, { type = "banner", text = "Mirror Clone Summoned!" })
    elseif e.mechanic == "time_slow" then
      for _, a in ipairs(allies) do
        a.statuses.chillTimer = 3.5
        a.statuses.silenceTimer = 2.5
      end
      emit(sim, { type = "banner", text = "Time Warp! Allies Slowed!" })
    else
      local r1 = rng:int(0, 2)
      e.telegraphRows = e.phase == 2 and { r1, (r1 + 1) % 3 } or { r1 }
      e.telegraphActive = true
      e.telegraphTimer = 1.65
      emit(sim, { type = "telegraph", text = e.name .. " Slam!" })
    end
  end
end

function M.step_combat(sim, rng, dt)
  if sim.done then return end
  dt = dt or M.DT
  sim.time = sim.time + dt
  sim.surge = math.min(100, (sim.surge or 0) + 5.5 * (sim.surgeMult or 1.0) * dt)
  sim.dotTimer = sim.dotTimer + dt
  sim.biomeTimer = sim.biomeTimer + dt
  sim.unstableTimer = sim.unstableTimer + dt

  local allies = living(sim.allies)
  local enemies = living(sim.enemies)
  if #allies == 0 then sim.done = true; sim.outcome = "loss"; return end
  if #enemies == 0 then sim.done = true; sim.outcome = "win"; return end

  -- Update burning tiles
  local kept_tiles = {}
  for _, bt in ipairs(sim.burningTiles) do
    bt.timer = bt.timer - dt
    if bt.timer > 0 then kept_tiles[#kept_tiles + 1] = bt end
  end
  sim.burningTiles = kept_tiles

  -- Environmental biome pulses
  if sim.biomeTimer >= 3.0 then
    sim.biomeTimer = 0
    if sim.biomeEffect == "regen" then
      local rh = (sim.biomeId == "sunken_sanctum") and 12 or 9
      for _, a in ipairs(allies) do apply_heal(sim, nil, a, has_item(sim.cores, "nature_core") and (rh + 12) or rh) end
    elseif has_item(sim.cores, "nature_core") then
      for _, a in ipairs(allies) do apply_heal(sim, nil, a, 12) end
    end
    if sim.biomeEffect == "tailwind" then
      for _, a in ipairs(allies) do a.moveSpeed = math.max(a.moveSpeed or 1, 1.15) end
    elseif sim.biomeId == "starlight_nexus" then
      for _, a in ipairs(allies) do a.cd = math.max(0.05, (a.cd or 0.3) * 0.78) end
    end
    if sim.biomeEffect == "burn_tiles" and math.floor(sim.time) % 6 < 3 then
      sim.burningTiles[#sim.burningTiles + 1] = { row = rng:int(0, 2), timer = 4.0 }
    elseif sim.biomeEffect == "void_pulse" and math.floor(sim.time) % 6 < 3 then
      for _, a in ipairs(allies) do
        a.hp = math.max(10, a.hp - math.floor(a.maxHp * 0.03))
        a.attack = math.floor(a.attack * 1.08)
      end
      emit(sim, { type = "text", x = 2, y = 1, text = "VOID PULSE!" })
    end
  end

  -- Unstable trait swing every 4s
  if sim.unstableTimer >= 4.0 then
    sim.unstableTimer = 0
    for _, a in ipairs(allies) do
      if a.trait == "unstable" then
        a.unstableMult = 0.85 + rng:next_float() * 0.50
      end
    end
  end

  -- Status DoTs (1s tick)
  if sim.dotTimer >= 1.0 then
    sim.dotTimer = 0
    local burn_rows = {}
    for _, bt in ipairs(sim.burningTiles) do burn_rows[bt.row] = true end
    for _, u in ipairs(allies) do
      if burn_rows[math.floor(u.y + 0.5)] then apply_damage(sim, nil, u, 14, true, { 0.96, 0.44, 0.20 }, false, rng) end
    end
    for _, u in ipairs(enemies) do
      if u.statuses.burnTimer > 0 then apply_damage(sim, nil, u, 10, true, { 0.96, 0.46, 0.20 }, false, rng) end
      if u.statuses.poisonStacks > 0 then apply_damage(sim, nil, u, u.statuses.poisonStacks * 5, true, { 0.56, 0.90, 0.34 }, false, rng) end
    end
  end

  -- Decay visual projectiles
  local pkeep = {}
  for _, p in ipairs(sim.projectiles) do
    p.life = p.life - dt
    if p.life > 0 then
      pkeep[#pkeep + 1] = p
    elseif p.kind == "fire" then
      emit(sim, { type = "fire_impact", x = p.toX, y = p.toY, isBoss = p.toBoss or false })
    end
  end
  sim.projectiles = pkeep

  -- Step allies
  for _, u in ipairs(allies) do
    if u.alive then
    u.flashTimer = math.max(0, u.flashTimer - dt)
    u.swingTimer = math.max(0, (u.swingTimer or 0) - dt)
    u.parryTimer = math.max(0, (u.parryTimer or 0) - dt)
    u.statuses.chillTimer = math.max(0, u.statuses.chillTimer - dt)
    u.statuses.silenceTimer = math.max(0, u.statuses.silenceTimer - dt)
    local cur_foes = living(sim.enemies)
    if #cur_foes == 0 then break end
    local target = pick_target(u, cur_foes, sim)
    local d = dist(u, target)

    local coward_retreat = (u.trait == "cowardly" and (u.hp / u.maxHp) < 0.35)
    local is_melee = (u.range or 1) <= 1.8
    local stop_d = is_melee and 0.55 or u.range
    local atk_reach = u.range + (is_melee and 0.58 or 0.35)
    local do_move = sim.order ~= "hold" and sim.order ~= "retreat" and not coward_retreat
    if sim.order == "retreat" or coward_retreat then
      u.x = math.max(0, u.x - u.moveSpeed * dt * (coward_retreat and 1.3 or 0.9))
    elseif sim.order == "protect" and u.role == "melee" then
      local back_x = math.max(0, u.homeX)
      if d > stop_d and (u.x < back_x + 2.2 or target.x <= 3.8) then
        local dx = target.x - u.x
        local dy = target.y - u.y
        u.x = math.min(4.2, math.max(0, u.x + (dx / math.max(0.01, d)) * u.moveSpeed * dt * 0.85))
        u.y = math.max(0, math.min(2, u.y + (dy / math.max(0.01, d)) * u.moveSpeed * dt * 0.7))
      end
    elseif d > stop_d and do_move then
      local dx = target.x - u.x
      local dy = target.y - u.y
      u.x = math.min(4.2, math.max(0, u.x + (dx / math.max(0.01, d)) * u.moveSpeed * dt))
      u.y = math.max(0, math.min(2, u.y + (dy / math.max(0.01, d)) * u.moveSpeed * dt * 0.75))
    end

    local spd_mult = (u.statuses.chillTimer > 0 and 0.72 or 1.0) * (coward_retreat and 1.45 or 1.0)
    u.cd = u.cd - dt * spd_mult
    if u.cd <= 0 and d <= atk_reach then
      u.cd = 1.0 / math.max(0.35, u.attackSpeed)
      u.energy = u.energy + 22 * (1 + (u.energyGain or 0))
      if u.energy >= u.energyMax then
        cast_ally_ability(sim, u, cur_foes, living(sim.allies), rng)
      else
        local is_magic = (u.role == "mage" or u.role == "support") and u.magicPower > u.attack
        local raw = is_magic and u.magicPower or u.attack
        raw = raw * (u.unstableMult or 1)
        if u.trait == "bloodthirsty" then raw = raw * (1 + math.min(0.40, (u.kills or 0) * 0.10)) end
        if u.trait == "loyal" then
          for _, other in ipairs(allies) do
            if other.uid ~= u.uid and dist(u, other) <= 1.45 then raw = raw * 1.14; break end
          end
        end
        if has_item(sim.cores, "blood_core") then raw = raw * 1.28 end
        if sim.order == "aggressive" then raw = raw * 1.18 end
        if sim.destinyMod == "blood_oath" then raw = raw * 1.35 end
        if u.equipEffect == "low_hp_rage" and u.hp < u.maxHp * 0.5 then raw = raw * 1.35 end

        local is_crit = rng:chance(u.critChance)
        if is_crit then raw = raw * u.critDamage end
        if u.range > 1.8 then
          local p_kind = (u.element == "fire" or u.equipEffect == "burn") and "fire" or (is_magic and "aether" or "arrow")
          sim.projectiles[#sim.projectiles + 1] = {
            fromX = u.x, fromY = u.y, toX = target.x, toY = target.y,
            fromBoss = u.isBoss or false, toBoss = target.isBoss or false,
            life = 0.28, maxLife = 0.28, kind = p_kind,
            color = p_kind == "fire" and { 1.0, 0.48, 0.14 } or (is_magic and { 0.72, 0.52, 0.98 } or { 0.98, 0.92, 0.56 }),
          }
          if p_kind == "fire" then emit(sim, { type = "fire", x = u.x, y = u.y, toX = target.x, toY = target.y, fromBoss = u.isBoss or false, toBoss = target.isBoss or false })
          elseif not is_magic then emit(sim, { type = "arrow", x = u.x, y = u.y }) end
        else
          u.swingTimer = 0.30
          local is_duel = (target.range or 1) <= 1.8
          if is_duel then
            target.swingTimer = math.max(target.swingTimer or 0, 0.28)
            target.parryTimer = 0.30
            emit(sim, { type = "clash", x = (u.x + target.x) * 0.5, y = (u.y + target.y) * 0.5, dir = 1, color = sim.swordColor or { 0.96, 0.81, 0.37 } })
          else
            emit(sim, { type = "slash", x = (u.x + target.x) * 0.5, y = target.y, dir = 1, color = sim.swordColor or { 0.96, 0.81, 0.37 } })
          end
        end
        apply_damage(sim, u, target, raw, is_magic, is_crit and { 1, 0.92, 0.34 } or { 0.98, 0.96, 0.88 }, is_crit, rng)

        -- Elemental & Equipment procs
        if target.alive then
          if u.element == "fire" or u.equipEffect == "burn" then target.statuses.burnTimer = 3.5 end
          if u.element == "frost" then target.statuses.chillTimer = 3.0 end
          if u.element == "venom" or u.equipEffect == "poison" then target.statuses.poisonStacks = target.statuses.poisonStacks + 1 end
        end
        -- Chain Sparks / Spark Core
        if is_crit and (has_item(sim.cores, "spark_core") or sim.destinyMod == "chain_crit") then
          for _, other in ipairs(cur_foes) do
            if other.uid ~= target.uid and other.alive and dist(target, other) <= 1.8 then
              apply_damage(sim, u, other, raw * 0.35, true, { 0.44, 0.88, 1.0 }, false, rng)
              break
            end
          end
        end
      end
    end
    end
  end

  -- Step enemies
  for _, e in ipairs(enemies) do
    if e.alive then
    e.flashTimer = math.max(0, e.flashTimer - dt)
    e.swingTimer = math.max(0, (e.swingTimer or 0) - dt)
    e.parryTimer = math.max(0, (e.parryTimer or 0) - dt)
    e.statuses.burnTimer = math.max(0, e.statuses.burnTimer - dt)
    e.statuses.chillTimer = math.max(0, e.statuses.chillTimer - dt)
    e.statuses.silenceTimer = math.max(0, e.statuses.silenceTimer - dt)
    local cur_allies = living(sim.allies)
    if #cur_allies == 0 then break end

    if e.isBoss then step_boss(sim, e, cur_allies, dt, rng) end

    -- Shieldbearer aura
    if e.archetype == "shieldbearer" then
      for _, other in ipairs(enemies) do
        if other.uid ~= e.uid and dist(e, other) <= 1.6 and other.shield < 12 then
          other.shield = math.min(18, other.shield + dt * 4)
        end
      end
    end

    local target = pick_target(e, cur_allies, sim)
    local d = dist(e, target)
    local e_is_melee = (e.range or 1) <= 1.8
    local move_spd = e.moveSpeed * (e.statuses.chillTimer > 0 and 0.72 or 1.0)
    local e_stop_dist = e_is_melee and 0.55 or e.range
    local e_atk_reach = e.range + (e_is_melee and 0.58 or 0.35)
    if d > e_stop_dist then
      local dx = target.x - e.x
      local dy = target.y - e.y
      e.x = math.max(0, math.min(4.6, e.x + (dx / math.max(0.01, d)) * move_spd * dt))
      e.y = math.max(0, math.min(2, e.y + (dy / math.max(0.01, d)) * move_spd * dt * 0.75))
    end

    local spd_mult = e.statuses.chillTimer > 0 and 0.75 or 1.0
    e.cd = e.cd - dt * spd_mult
    if e.cd <= 0 then
      local healed = false
      if e.archetype == "healer" then
        local low = nil
        local low_pct = 0.95
        for _, o in ipairs(enemies) do
          if o.alive and (o.hp / math.max(1, o.maxHp)) < low_pct then
            low_pct = o.hp / math.max(1, o.maxHp)
            low = o
          end
        end
        if low then
          e.cd = 1.8
          apply_heal(sim, nil, low, e.magicPower * 1.4)
          healed = true
        end
      end
      if not healed then
      if e.archetype == "summoner" and e.summonCount < 2 and #sim.enemies < 8 then
        e.cd = 2.2
        e.summonCount = e.summonCount + 1
        sim.spawnEnemyFn("swarmer", math.min(2, math.max(0, math.floor(e.y + 0.5))), math.max(1.5, e.x - 0.5), false, 0.8)
        emit(sim, { type = "text", x = e.x, y = e.y, text = "SUMMON!" })
      end
      if d <= e_atk_reach and (not healed) then
        e.cd = 1.0 / math.max(0.35, e.attackSpeed)
        local dmg_mult = sim.order == "aggressive" and 1.15 or 1.0
        if e.range > 1.8 then
          local ep_kind = (e.archetype == "archer") and "arrow" or ((e.archetype == "caster" or e.archetype == "pyro") and "fire" or "hex")
          sim.projectiles[#sim.projectiles + 1] = {
            fromX = e.x, fromY = e.y, toX = target.x, toY = target.y,
            fromBoss = e.isBoss or false, toBoss = target.isBoss or false,
            life = 0.28, maxLife = 0.28, kind = ep_kind,
            color = ep_kind == "fire" and { 1.0, 0.42, 0.14 } or { 0.96, 0.34, 0.34 },
          }
          if e.archetype == "archer" then emit(sim, { type = "arrow", x = e.x, y = e.y })
          elseif ep_kind == "fire" then emit(sim, { type = "fire", x = e.x, y = e.y, toX = target.x, toY = target.y, fromBoss = e.isBoss or false, toBoss = target.isBoss or false }) end
        else
          e.swingTimer = 0.30
          local is_duel = (target.range or 1) <= 1.8
          if is_duel then
            target.swingTimer = math.max(target.swingTimer or 0, 0.28)
            target.parryTimer = 0.30
            emit(sim, { type = "clash", x = (e.x + target.x) * 0.5, y = (e.y + target.y) * 0.5, dir = -1, color = { 0.98, 0.44, 0.52 } })
          else
            emit(sim, { type = "slash", x = (e.x + target.x) * 0.5, y = target.y, dir = -1, color = { 0.98, 0.44, 0.52 } })
          end
        end
        local raw = (e.archetype == "mimic" and target.attack) and math.max(e.attack, target.attack * 0.75) or e.attack
        apply_damage(sim, e, target, raw * dmg_mult, e.archetype == "disruptor", { 0.96, 0.42, 0.42 }, false, rng)
        if e.archetype == "disruptor" and target.alive then
          target.energy = math.max(0, target.energy - 18)
          target.statuses.chillTimer = 2.0
        end
      end
      end
    end
    end
  end

  -- Gentle anti-overlap separation so units stay clearly readable WITHOUT pushing melee fighters out of range!
  local function separate_group(list, min_dx, min_dy, xmin, xmax)
    local n = #list
    for i = 1, n do
      local a = list[i]
      if a.alive then
        for j = i + 1, n do
          local b = list[j]
          if b.alive then
            local dx = b.x - a.x
            local dy = b.y - a.y
            local req_x = min_dx + ((a.isBoss or b.isBoss) and 0.10 or 0)
            local req_y = min_dy + ((a.isBoss or b.isBoss) and 0.08 or 0)
            if math.abs(dx) < req_x and math.abs(dy) < req_y then
              local px = (req_x - math.abs(dx)) * 0.16
              local py = (req_y - math.abs(dy)) * 0.24
              local sx = (dx >= 0) and 1 or -1
              local sy = (dy >= 0) and 1 or -1
              if math.abs(dx) < 0.01 then sx = ((i % 2 == 0) and 1 or -1) end
              if math.abs(dy) < 0.01 then sy = ((j % 2 == 0) and 1 or -1) end
              a.x = math.max(xmin, math.min(xmax, a.x - sx * px * 0.50))
              b.x = math.max(xmin, math.min(xmax, b.x + sx * px * 0.50))
              a.y = math.max(0.0, math.min(2.0, a.y - sy * py))
              b.y = math.max(0.0, math.min(2.0, b.y + sy * py))
            end
          end
        end
      end
    end
  end
  separate_group(sim.allies, 0.46, 0.42, 0.05, 4.15)
  separate_group(sim.enemies, 0.48, 0.42, 0.45, 4.65)

  -- Real-time live power recalculation every tick (living allies vs living enemies)
  sim.allyPower = M.compute_army_power(sim.allies)
  sim.enemyPower = M.compute_army_power(sim.enemies)

  if #living(sim.allies) == 0 then sim.done = true; sim.outcome = "loss"
  elseif #living(sim.enemies) == 0 then sim.done = true; sim.outcome = "win"
  elseif sim.time > 140 then sim.done = true; sim.outcome = "loss" end
end

local function build_tag_ally(u, relics, x, y, opts)
  opts = opts or {}
  local meta_unlocks = opts.metaUnlocks or {}
  local eq_sw = opts.equippedSword
  local eff = units_mod.compute_effective_stats(u, relics or {})
  if has_item(meta_unlocks, "combat_might") then
    eff.attack = math.floor(eff.attack * 1.15)
    eff.magicPower = math.floor(eff.magicPower * 1.15)
  end
  if has_item(meta_unlocks, "combat_iron") then
    eff.maxHp = math.floor(eff.maxHp * 1.15)
    eff.armor = eff.armor + 10
  end
  if has_item(meta_unlocks, "combat_crit") then
    eff.critChance = eff.critChance + 0.10
    eff.critDamage = eff.critDamage + 0.25
  end
  if eq_sw then
    if (tonumber(eq_sw.atk) or 0) > 0 then eff.attack = eff.attack + (tonumber(eq_sw.atk) or 0) end
    if (tonumber(eq_sw.mag) or 0) > 0 then eff.magicPower = eff.magicPower + (tonumber(eq_sw.mag) or 0) end
    if (tonumber(eq_sw.spd) or 0) > 0 then eff.attackSpeed = eff.attackSpeed * (1 + (tonumber(eq_sw.spd) or 0)) end
    if (tonumber(eq_sw.crit) or 0) > 0 then eff.critChance = eff.critChance + (tonumber(eq_sw.crit) or 0) end
  end
  local has_surge = has_item(meta_unlocks, "combat_surge")
  local eq = u.equipmentId and items.EQUIPMENT[u.equipmentId] or nil
  local ab = units_mod.get_unit_ability(u)
  local tx = math.max(0, math.min(4, x or u.col or 1))
  local ty = math.max(0, math.min(2, y or u.row or 1))
  return {
    uid = u.uid, team = "ally", baseId = u.baseId, evolutionId = u.evolutionId,
    name = u.name, role = u.role, family = u.family, stars = u.stars or 1,
    x = tx, y = ty, homeX = tx, homeY = ty,
    hp = math.min(eff.maxHp, math.max(math.floor(eff.maxHp * 0.45), u.currentHp or eff.maxHp)),
    maxHp = eff.maxHp, shield = 25,
    attack = eff.attack, magicPower = eff.magicPower, armor = eff.armor, resistance = eff.resistance,
    attackSpeed = eff.attackSpeed, critChance = math.min(0.90, eff.critChance), critDamage = eff.critDamage,
    range = eff.range, moveSpeed = eff.moveSpeed,
    lifesteal = eff.lifesteal or 0, dodge = eff.dodge or 0, energyGain = (eff.energyGain or 0) + (has_surge and 0.30 or 0),
    trait = u.trait, element = u.element, equipEffect = eq and eq.effect or nil,
    energy = has_surge and math.floor((ab.energyCost or 100) * 0.5) or 35, energyMax = ab.energyCost or 100, cd = 0.15,
    ability = ab,
    unstableMult = 1.0, kills = 0,
    statuses = { burnTimer = 0, poisonStacks = 0, chillTimer = 0, silenceTimer = 0 },
    alive = true, damageDealt = 0, healingDone = 0, flashTimer = 0.28,
  }
end

function M.swap_ally(sim, out_uid, in_unit, relics, opts)
  if not sim or sim.done or not in_unit then return false, "Combat not active" end
  local out_idx, x, y = nil, in_unit.col or 1, in_unit.row or 1
  for i, a in ipairs(sim.allies) do
    if a.alive and (not out_uid or a.uid == out_uid) then out_idx = i; x = a.x; y = a.y; break end
  end
  if not out_idx then
    for i, a in ipairs(sim.allies) do if a.alive then out_idx = i; x = a.x; y = a.y; break end end
  end
  local snap = nil
  if out_idx then
    local out = sim.allies[out_idx]
    snap = { uid = out.uid, name = out.name, hp = out.hp, maxHp = out.maxHp, damageDealt = out.damageDealt or 0, healingDone = out.healingDone or 0 }
    sim.tagHistory = sim.tagHistory or {}
    sim.tagHistory[#sim.tagHistory + 1] = snap
    table.remove(sim.allies, out_idx)
  end
  local inc = build_tag_ally(in_unit, relics, x, y, opts)
  sim.allies[#sim.allies + 1] = inc
  emit(sim, { type = "text", x = inc.x, y = inc.y, text = "TAG IN!" })
  return true, inc, snap
end

function M.deploy_reserve_ally(sim, in_unit, relics, opts)
  if not sim or sim.done or not in_unit then return false, "Combat not active" end
  for _, a in ipairs(sim.allies) do if a.alive and a.uid == in_unit.uid then return false, "Already fighting" end end
  local inc = build_tag_ally(in_unit, relics, in_unit.col or 1, in_unit.row or 1, opts)
  sim.allies[#sim.allies + 1] = inc
  emit(sim, { type = "text", x = inc.x, y = inc.y, text = "+ " .. inc.name })
  return true, inc
end

-- In-fight Health Bandage Revive (60% HP) & Emergency Mend (+45% HP)!
function M.use_bandage(sim, target_uid)
  if not sim or sim.done then return false, "Combat not active" end
  local fallen = {}
  for _, a in ipairs(sim.allies) do if not a.alive then fallen[#fallen + 1] = a end end
  if #fallen > 0 then
    local hero = fallen[1]
    if target_uid then
      for _, f in ipairs(fallen) do if f.uid == target_uid then hero = f; break end end
    end
    local heal_hp = math.max(40, math.floor(hero.maxHp * 0.60 + 0.5))
    hero.alive = true
    hero.hp = heal_hp
    hero.shield = math.max(hero.shield or 0, math.floor(hero.maxHp * 0.12))
    hero.flashTimer = 0.45
    hero.statuses = { burnTimer = 0, poisonStacks = 0, chillTimer = 0, silenceTimer = 0 }
    emit(sim, { type = "revive", x = hero.x, y = hero.y, amount = heal_hp, name = hero.name })
    emit(sim, { type = "text", x = hero.x, y = hero.y - 0.35, text = "REVIVED!" })
    return true, { mode = "revive", hero = hero, amount = heal_hp }
  end
  local best = nil
  local best_r = 2.0
  for _, a in ipairs(sim.allies) do
    if a.alive then
      if target_uid and a.uid == target_uid then best = a; break end
      local r = a.hp / math.max(1, a.maxHp)
      if r < best_r then best_r = r; best = a end
    end
  end
  if not best then return false, "No allies available" end
  if best.hp >= best.maxHp then return false, "Squad at full HP!" end
  local gain = math.max(25, math.floor(best.maxHp * 0.45 + 0.5))
  local before = best.hp
  best.hp = math.min(best.maxHp, best.hp + gain)
  local actual = best.hp - before
  best.healingDone = (best.healingDone or 0) + actual
  best.flashTimer = 0.25
  emit(sim, { type = "heal", x = best.x, y = best.y, amount = actual })
  emit(sim, { type = "text", x = best.x, y = best.y - 0.3, text = "+" .. actual .. " HP" })
  return true, { mode = "heal", hero = best, amount = actual }
end

return M
