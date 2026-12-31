-- RunManager: Pure Lua gameplay controller cleanly decoupled from LÖVE2D graphics & audio.
local content = require("src.data.content")
local items = require("src.data.items")
local meta_data = require("src.data.meta")
local rng_mod = require("src.core.rng")
local slot_engine = require("src.core.slot_engine")
local economy = require("src.core.economy")
local units_mod = require("src.core.units")
local combat_mod = require("src.core.combat")
local director = require("src.core.director")
local game_balance = require("src.core.game_balance")
local rewards = require("src.core.rewards")
local save = require("src.core.save")

local M = {}

local function contains(list, val)
  for i = 1, #(list or {}) do if list[i] == val then return true end end
  return false
end

local function add_unique(list, val)
  if not contains(list, val) then list[#list + 1] = val end
end

local function log_msg(state, msg)
  state.logs = state.logs or {}
  table.insert(state.logs, 1, msg)
  if #state.logs > 24 then table.remove(state.logs) end
end

function M.new_run(opts, meta_state)
  opts = opts or {}
  meta_state = meta_state or save.default_meta()
  local mode = opts.mode or "campaign"
  local cmd = content.COMMANDERS[opts.commanderId or "warlord"] or content.COMMANDERS.warlord
  local daily = mode == "daily" and director.get_daily_challenge() or nil
  local seed = daily and daily.seed or (opts.seed or ("FORGE-" .. tostring(math.random(100, 999))))
  local rsvc = rng_mod.RngService.new(seed)

  local eco = economy.create_economy()
  eco.gold = cmd.startingGold + (contains(meta_state.unlocks, "start_gold") and 22 or 0)
  eco.essence = 2 + (contains(meta_state.unlocks, "start_essence") and 2 or 0) + (cmd.id == "shadowcaller" and 2 or 0)
  eco.nudges = 1 + (contains(meta_state.unlocks, "start_nudge") and 1 or 0) + (cmd.id == "mechanic" and 1 or 0)
  eco.rotates = 1 + (contains(meta_state.unlocks, "start_nudge") and 1 or 0)
  eco.rerolls = cmd.startingRerolls
  eco.wildTokens = cmd.startingWildTokens + (contains(meta_state.unlocks, "unlock_frost") and 1 or 0)
  eco.spinCost = cmd.spinCost
  eco.colRerollCost = cmd.colRerollCost

  local cores = {}
  local relics = {}
  for _, rid in ipairs(cmd.startingRelics or {}) do relics[#relics + 1] = rid end
  local units = {}
  local starter = units_mod.create_unit(cmd.startingUnit, 1, cmd.startingUnit == "arcanist" and 0 or 2)
  units[#units + 1] = starter
  add_unique(meta_state.discoveredUnits, starter.baseId)

  if mode == "boss_rush" then
    eco.gold = 150; eco.rerolls = 3; eco.wildTokens = 2
    units[#units + 1] = units_mod.create_unit("wisp", 0, 0)
  elseif mode == "daily" and daily then
    if daily.rule.id == "double_wild" then eco.wildTokens = eco.wildTokens + 2; cores[#cores + 1] = "echo_core"
    elseif daily.rule.id == "pack_hunt" then cores[#cores + 1] = "pack_core"; units[#units + 1] = units_mod.create_unit("warg", 2, 1)
    elseif daily.rule.id == "blood_pact" then cores[#cores + 1] = "blood_core"; eco.gold = eco.gold + 40
    elseif daily.rule.id == "no_reroll" then eco.rerolls = 0; eco.gold = eco.gold + 60 end
  elseif mode == "lab" then
    eco.gold = 999; eco.rerolls = 99; eco.wildTokens = 99; eco.nudges = 99; eco.rotates = 99
    units[#units + 1] = units_mod.create_unit("ironclad", 0, 2)
    units[#units + 1] = units_mod.create_unit("skirmisher", 2, 0)
    units[#units + 1] = units_mod.create_unit("wisp", 0, 0)
    for _, u in ipairs(units) do u.readyToEvolve = true end
    cores = { "echo_core", "spark_core" }
    relics = { "whetstone", "ember_sigil" }
  end

  local start_debt = (cmd.id == "fortune_seeker") and 0.10 or 0
  local state = {
    saveSlot = opts.saveSlot or 1,
    seedLabel = seed,
    commanderId = cmd.id,
    mode = mode,
    dailyRule = daily and daily.rule or nil,
    endless = false,
    rngSnap = rsvc:snapshot(),
    wave = (mode == "lab") and 6 or (opts.startWave or 1),
    lives = (mode == "boss_rush") and 2 or cmd.startingLives,
    armyCap = (mode == "lab") and 9 or (cmd.armyCapBase + (contains(meta_state.unlocks, "tactics_cap") and 1 or 0)),
    economy = eco,
    slot = slot_engine.create_slot_state(),
    units = units,
    cores = cores,
    relics = relics,
    inventoryEquipment = (mode == "lab") and { "flame_blade", "vampiric_fang", "stormfeather" } or {},
    rewardChoices = {},
    mapChoices = {},
    shopState = nil,
    pendingContract = nil,
    activeRivalWave = nil,
    duplicateNextSummon = false,
    fateDebt = start_debt,
    destinyMod = nil,
    destinyRolledThisWave = false,
    order = "balanced",
    stats = { spins = 0, matches = 0, jackpots = 0, summons = #units, absorbs = 0, evolutions = 0, damageDealt = 0 },
    actionLog = {},
    logs = { "Ready. Pull lever or press Space to Spin!" },
    lastReport = {},
    result = nil, resultReason = "",
  }
  return state
end

function M.current_wave_def(state)
  local locked_biome = (state.preferredBiome and state.preferredBiome ~= "") and state.preferredBiome
    or (state.arenaMap and state.arenaMap.biomeId)
    or "ancient_forest"
  -- Keep preferredBiome locked so arenas never silently switch mid-run!
  if not state.preferredBiome or state.preferredBiome == "" then
    state.preferredBiome = locked_biome
  end
  local wave
  if state.activeMapWave then
    wave = state.activeMapWave
  elseif state.activeRivalWave then
    wave = {}
    for k, v in pairs(state.activeRivalWave) do wave[k] = v end
    wave.biome = locked_biome
  else
    wave = director.get_wave_def(state.wave, state.mode, locked_biome)
  end
  -- Work on a copy so the active save's wave is never permanently scaled.
  return game_balance.scale_wave(wave)
end

local function find_free_cell(units, pref_col)
  local cols = { pref_col or 2, 2, 1, 0 }
  for _, c in ipairs(cols) do
    for _, r in ipairs({ 1, 0, 2 }) do
      local taken = false
      for _, u in ipairs(units) do
        if u.row == r and u.col == c then taken = true; break end
      end
      if not taken then return r, c end
    end
  end
  return nil, nil
end

function M.summon_unit(state, meta_state, unit_id, source, force_adv)
  local def = content.UNITS[unit_id] or content.UNITS.vanguard
  add_unique(meta_state.discoveredUnits, def.id)
  if #state.units >= state.armyCap then
    economy.add_shards(state.economy, def.id, 2)
    state.economy.gold = state.economy.gold + 15
    log_msg(state, "Roster full: +15g & +2 " .. def.name .. " shards.")
    return nil
  end
  local r, c = find_free_cell(state.units, def.preferredCol)
  if not r then return nil end

  local rsvc = rng_mod.RngService.restore(state.rngSnap)
  local srng = rsvc:stream("slot")
  local is_adv = force_adv or srng:chance(0.16)
  local trait = units_mod.roll_trait(srng)
  state.rngSnap = rsvc:snapshot()

  local u = units_mod.create_unit(def.id, r, c, { advanced = is_adv, trait = trait.id })
  u.benched = false
  u.currentHp = units_mod.compute_effective_stats(u, state.relics).maxHp
  if state.deployLimit and state.deployLimit < #state.units then
    local new_lim = math.floor(state.deployLimit) + 1
    table.insert(state.units, new_lim, u)
    state.deployLimit = (new_lim >= #state.units) and nil or new_lim
  else
    state.units[#state.units + 1] = u
    if state.deployLimit and state.deployLimit >= #state.units then state.deployLimit = nil end
  end
  state.stats.summons = state.stats.summons + 1
  log_msg(state, source .. ": +" .. (is_adv and "ADV " or "") .. u.name)

  if state.duplicateNextSummon then
    state.duplicateNextSummon = false
    M.summon_unit(state, meta_state, def.id, "Duplicate Oath", false)
  end
  return u
end

local function resolve_eval(state, meta_state, eval, source)
  local has_echo = contains(state.cores, "echo_core")
  local has_forge = contains(state.cores, "forge_core")
  local has_pack = contains(state.cores, "pack_core")
  local spawned = {}

  if eval.partialGold and eval.partialGold > 0 then
    state.economy.gold = state.economy.gold + eval.partialGold
  end
  if eval.curseTriggers and eval.curseTriggers > 0 then
    state.fateDebt = state.fateDebt + 0.12
    state.economy.gold = state.economy.gold + 45
    log_msg(state, "Rift Curse ×3: +45g & +12% Debt!")
  end
  for sid, cnt in pairs(eval.shardGrants or {}) do
    local sym = items.SYMBOLS[sid]
    if sym and sym.unitId then
      local n = economy.add_shards(state.economy, sym.unitId, cnt)
      for _ = 1, n do
        local u = M.summon_unit(state, meta_state, sym.unitId, "Shard Forge")
        if u then spawned[#spawned + 1] = u end
      end
    end
  end

  if #eval.wins == 0 then
    if (eval.partialGold or 0) > 0 then log_msg(state, "Near miss: +" .. eval.partialGold .. "g")
    else log_msg(state, "No match — Fortune charged.") end
    return spawned
  end

  local rsvc = rng_mod.RngService.restore(state.rngSnap)
  local srng = rsvc:stream("slot")
  for _, w in ipairs(eval.wins) do
    state.stats.matches = state.stats.matches + 1
    if has_pack then state.economy.gold = state.economy.gold + 12 end
    if w.kind == "jackpot" then
      state.stats.jackpots = state.stats.jackpots + 1
      state.economy.gold = state.economy.gold + 65
      state.economy.gems = (state.economy.gems or 0) + 2
      state.economy.coins = (state.economy.coins or 0) + 2
      economy.add_bandages(state.economy, 2)
      meta_state.bandagesCollected = (meta_state.bandagesCollected or 0) + 2
      state.economy.rerolls = state.economy.rerolls + 1
      local u = M.summon_unit(state, meta_state, srng:pick(content.UNIT_ORDER), "Jackpot", true)
      if u then spawned[#spawned + 1] = u end
      log_msg(state, "JACKPOT! +65g, +2 Gems, +2 Coins, +2 Bandages!")
    elseif w.kind == "treasure" then
      state.economy.gold = state.economy.gold + 38
      state.economy.coins = (state.economy.coins or 0) + 2
      economy.add_bandages(state.economy, 1)
      meta_state.bandagesCollected = (meta_state.bandagesCollected or 0) + 1
      state.economy.rerolls = state.economy.rerolls + 1
      log_msg(state, "Coins ×3: +38g, +2 Coins, +1 Bandage!")
    elseif w.kind == "unit" and w.unitId then
      state.economy.coins = (state.economy.coins or 0) + 1
      local dup = false
      for _, u in ipairs(state.units) do if u.baseId == w.unitId then dup = true; break end end
      local u = M.summon_unit(state, meta_state, w.unitId, source)
      if u then spawned[#spawned + 1] = u end
      if dup and has_forge then state.economy.gold = state.economy.gold + 16 end
      if has_echo then
        if economy.add_shards(state.economy, w.unitId, 1) > 0 then
          M.summon_unit(state, meta_state, w.unitId, "Echo Shard")
        end
        if srng:chance(0.35) then M.summon_unit(state, meta_state, w.unitId, "Echo") end
      end
    end
  end
  state.rngSnap = rsvc:snapshot()
  return spawned
end

function M.spin(state, meta_state)
  local cmd = content.COMMANDERS[state.commanderId] or content.COMMANDERS.warlord
  local locks = 0
  for i = 1, 9 do if state.slot.locks[i] then locks = locks + 1 end end
  local cost = state.economy.spinCost + locks * cmd.lockCost
  if not economy.spend_gold(state.economy, cost) then
    return { ok = false, reason = "Need " .. cost .. "g to spin." }
  end

  local rsvc = rng_mod.RngService.restore(state.rngSnap)
  local srng = rsvc:stream("slot")
  local opts = {
    hasLuckyGear = contains(state.relics, "lucky_gear"),
    hasDominion = contains(state.cores, "dominion_core"),
    hasGoldenLedger = contains(state.relics, "golden_ledger"),
    favoredFamily = cmd.favoredFamily,
  }
  local res = slot_engine.spin_machine(state.slot, srng, opts)

  if contains(state.cores, "mirror_core") and not state.slot.locks[5] and srng:chance(0.28) then
    local edge = srng:pick({ 1, 2, 3, 4, 6, 7, 8, 9 })
    state.slot.grid[5] = state.slot.grid[edge]
    res.evaluation = require("src.core.payline").evaluate_grid(state.slot.grid, opts)
    state.slot.lastEvaluation = res.evaluation
  end
  if contains(state.cores, "chaos_core") and srng:chance(0.20) then
    state.economy.wildTokens = state.economy.wildTokens + 1
    log_msg(state, "Chaos Core: +1 Wild Token!")
  end

  state.rngSnap = rsvc:snapshot()
  state.stats.spins = state.stats.spins + 1
  local spawned = resolve_eval(state, meta_state, res.evaluation, "Spin")
  if #res.evaluation.wins > 0 then
    for _, idx in ipairs(res.evaluation.matchedCells) do state.slot.locks[idx] = false end
  end
  state.actionLog[#state.actionLog + 1] = "spin"
  return { ok = true, evaluation = res.evaluation, fortuneTriggered = res.fortuneTriggered, spawned = spawned }
end

function M.reroll_column(state, meta_state, col)
  local paid = economy.spend_col_reroll(state.economy)
  if not paid.ok then return paid end
  local cmd = content.COMMANDERS[state.commanderId] or content.COMMANDERS.warlord
  local rsvc = rng_mod.RngService.restore(state.rngSnap)
  local res = slot_engine.reroll_column(state.slot, col, rsvc:stream("slot"), {
    hasLuckyGear = contains(state.relics, "lucky_gear"),
    hasDominion = contains(state.cores, "dominion_core"),
    hasGoldenLedger = contains(state.relics, "golden_ledger"),
    favoredFamily = cmd.favoredFamily,
  })
  if not res.ok then
    if paid.mode == "charge" then state.economy.rerolls = state.economy.rerolls + 1
    else state.economy.gold = state.economy.gold + state.economy.colRerollCost end
    return res
  end
  state.rngSnap = rsvc:snapshot()
  resolve_eval(state, meta_state, res.evaluation, "Col " .. col)
  state.actionLog[#state.actionLog + 1] = "rr:" .. col
  return res
end

function M.nudge(state, meta_state, idx)
  if (state.economy.nudges or 0) <= 0 then return { ok = false, reason = "No Nudge charges left." } end
  local res = slot_engine.nudge_column(state.slot, idx)
  if not res.ok then return res end
  state.economy.nudges = state.economy.nudges - 1
  resolve_eval(state, meta_state, res.evaluation, "Nudge")
  return res
end

function M.rotate(state, meta_state, tl)
  if (state.economy.rotates or 0) <= 0 then return { ok = false, reason = "No Rotate charges left." } end
  local res = slot_engine.rotate_2x2(state.slot, tl)
  if not res.ok then return res end
  state.economy.rotates = state.economy.rotates - 1
  resolve_eval(state, meta_state, res.evaluation, "2x2 Turn")
  return res
end

function M.convert_wild(state, meta_state, idx)
  if state.economy.wildTokens <= 0 then return { ok = false, reason = "No Wild Tokens left." } end
  local res = slot_engine.convert_to_wild(state.slot, idx)
  if not res.ok then return res end
  state.economy.wildTokens = state.economy.wildTokens - 1
  resolve_eval(state, meta_state, res.evaluation, "Wild")
  return res
end

function M.take_debt_pact(state, pact_id)
  for _, p in ipairs(meta_data.DEBT_PACTS) do
    if p.id == pact_id then
      state.economy.gold = state.economy.gold + (p.gold or 0)
      state.economy.rerolls = state.economy.rerolls + (p.rerolls or 0)
      state.economy.wildTokens = state.economy.wildTokens + (p.wildTokens or 0)
      if p.duplicateNext then state.duplicateNextSummon = true end
      state.fateDebt = state.fateDebt + p.debt
      log_msg(state, p.name .. " (+" .. math.floor(p.debt * 100) .. "% Debt)")
      return { ok = true, pact = p }
    end
  end
  return { ok = false, reason = "Unknown pact." }
end

function M.roll_destiny(state)
  if state.destinyRolledThisWave then return { ok = false, reason = "Already rolled this wave." } end
  if not economy.spend_gold(state.economy, 15) then return { ok = false, reason = "Need 15g." } end
  local rsvc = rng_mod.RngService.restore(state.rngSnap)
  local mod = rsvc:stream("rewards"):pick(meta_data.DESTINY_MODS)
  state.rngSnap = rsvc:snapshot()
  state.destinyMod = mod.id
  state.destinyRolledThisWave = true
  log_msg(state, "Destiny: " .. mod.name)
  return { ok = true, mod = mod }
end

function M.create_combat(state, meta_state, opts)
  opts = opts or {}
  local wdef = M.current_wave_def(state)
  local rsvc = rng_mod.RngService.restore(state.rngSnap)
  local combat_units = opts.activeUnits
  if not combat_units then
    local pool = {}
    for _, u in ipairs(state.units or {}) do if not u.benched then pool[#pool + 1] = u end end
    if #pool == 0 and #(state.units or {}) > 0 then pool[1] = state.units[1] end
    local lim = state.deployLimit
    if type(lim) == "number" and lim >= 1 and lim < #pool then
      combat_units = {}
      for i = 1, lim do combat_units[i] = pool[i] end
    else
      combat_units = pool
    end
  end
  local sim = combat_mod.create_combat_sim(combat_units, wdef, state.relics, rsvc:stream("combat"), {
    overclockDebt = state.economy.overclockDebt,
    fateDebt = state.fateDebt,
    cores = state.cores,
    order = state.order,
    destinyMod = state.destinyMod,
    gold = state.economy.gold,
    metaUnlocks = (meta_state and meta_state.unlocks) or {},
    equippedSword = meta_state and meta_state.equippedSword or nil,
  })
  state.rngSnap = rsvc:snapshot()
  state.economy.overclockDebt = 0
  state.slot.overclockActive = false
  return sim
end

function M.evaluate_achievements(meta_state, run_state, outcome)
  local unlocked = {}
  local function grant(id)
    if not contains(meta_state.achievements, id) then
      meta_state.achievements[#meta_state.achievements + 1] = id
      unlocked[#unlocked + 1] = id
    end
  end
  if outcome == "victory" and run_state.mode == "campaign" then grant("first_win") end
  if outcome == "victory" and run_state.mode == "boss_rush" then grant("boss_rush_win") end
  if (run_state.stats.jackpots or 0) > 0 then grant("first_jackpot") end
  if (meta_state.totalEvolutions or 0) >= 5 then grant("five_evos") end
  if run_state.economy.gold >= 200 then grant("rich_run") end
  if #meta_state.discoveredUnits >= 8 then grant("collector") end
  if outcome == "wave_win" and run_state.fateDebt >= 0.30 then grant("debt_daredevil") end
  if #units_mod.compute_active_bonds(run_state.units) >= 2 then grant("bond_master") end
  return unlocked
end

function M.finish_combat(state, meta_state, sim)
  local wdef = M.current_wave_def(state)
  state.lastReport = {}
  for _, a in ipairs(sim.allies) do
    state.stats.damageDealt = state.stats.damageDealt + math.floor(a.damageDealt or 0)
    state.lastReport[#state.lastReport + 1] = {
      name = a.name, baseId = a.evolutionId or a.baseId,
      damage = math.floor(a.damageDealt or 0), healing = math.floor(a.healingDone or 0),
    }
    for _, u in ipairs(state.units) do
      if u.uid == a.uid then
        local eff = units_mod.compute_effective_stats(u, state.relics)
        local heal_pct = contains(state.relics, "lifeblood_vial") and 0.22 or 0.14
        u.currentHp = a.alive and math.min(eff.maxHp, math.floor(a.hp + eff.maxHp * heal_pct)) or math.floor(eff.maxHp * 0.55)
        u.fightsTogether = (u.fightsTogether or 0) + 1
      end
    end
  end
  table.sort(state.lastReport, function(x, y) return x.damage > y.damage end)

  if sim.outcome == "win" then
    local was_rival = state.activeRivalWave ~= nil
    state.activeRivalWave = nil
    local gilded = (state.destinyMod == "gilded") and 35 or 0
    local dividend = contains(meta_state.unlocks, "lucky_dividend") and 12 or 0
    state.economy.gold = state.economy.gold + wdef.goldReward + gilded + dividend
    state.economy.essence = (state.economy.essence or 0) + (wdef.isBoss and 2 or 1)
    state.economy.gems = (state.economy.gems or 0) + (wdef.isBoss and 3 or (state.wave % 2 == 0 and 1 or 0))
    state.economy.coins = (state.economy.coins or 0) + (wdef.isBoss and 4 or 2)
    local b_gain = wdef.isBoss and 2 or 1
    economy.add_bandages(state.economy, b_gain)
    meta_state.bandagesCollected = (meta_state.bandagesCollected or 0) + b_gain
    meta_state.discoveredBandage = true
    state.economy.rotates = math.max(1, state.economy.rotates or 0)
    state.economy.rerolls = state.economy.rerolls + (wdef.rerollReward or 1)
    if contains(state.cores, "chrono_core") then state.economy.rerolls = state.economy.rerolls + 1 end
    if contains(state.relics, "nudge_cog") or state.wave % 2 == 0 then state.economy.nudges = (state.economy.nudges or 0) + 1 end
    if contains(state.relics, "brass_clock") and state.wave % 2 == 0 then state.economy.rerolls = state.economy.rerolls + 1 end
    state.destinyMod = nil
    state.destinyRolledThisWave = false
    state.shopState = nil
    slot_engine.clear_locks(state.slot)

    if wdef.isBoss then
      add_unique(meta_state.achievements, "boss_slayer")
      if state.wave >= 12 then add_unique(meta_state.achievements, "reel_survivor") end
    end
    if state.mode ~= "lab" and state.wave > meta_state.bestWave then meta_state.bestWave = state.wave end
    M.evaluate_achievements(meta_state, state, "wave_win")
    save.save_meta(meta_state)

    if state.mode == "lab" then
      return { status = "lab_clear", time = sim.time }
    end

    if was_rival then
      state.economy.essence = state.economy.essence + 1
      return { status = "rival_win" }
    end

    local final_wave = (state.mode == "boss_rush") and 5 or #meta_data.WAVES
    if not state.endless and not state.activeMapNodeId and not state.returnToWorldMap and state.wave >= final_wave then
      local embers = 45 + state.wave * 6
      meta_state.runsPlayed = meta_state.runsPlayed + 1
      meta_state.wins = meta_state.wins + 1
      meta_state.embers = (meta_state.embers or 0) + embers
      M.evaluate_achievements(meta_state, state, "victory")
      save.save_meta(meta_state)
      save.clear_run(state.saveSlot)
      state.result = "victory"
      state.resultReason = "Victory! +" .. embers .. " Embers"
      return { status = "victory", embers = embers }
    end

    local rsvc = rng_mod.RngService.restore(state.rngSnap)
    state.rewardChoices = rewards.generate_reward_choices(state, rsvc:stream("rewards"))
    state.rngSnap = rsvc:snapshot()
    if state.mode ~= "lab" then save.save_run(state.saveSlot, state) end
    return { status = "reward" }
  else
    state.activeRivalWave = nil
    local lost_on_map = state.activeMapNodeId ~= nil
    if (wdef.isJudgment and not lost_on_map) or state.lives <= 1 then
      state.activeMapNodeId = nil
      state.activeMapWave = nil
      local embers = 12 + state.wave * 4
      state.lives = math.max(0, state.lives - 1)
      meta_state.runsPlayed = meta_state.runsPlayed + 1
      meta_state.embers = (meta_state.embers or 0) + embers
      save.save_meta(meta_state)
      save.clear_run(state.saveSlot)
      state.result = "defeat"
      state.resultReason = "Defeated on Wave " .. state.wave .. " (+" .. embers .. " Embers)"
      return { status = "defeat", embers = embers }
    else
      state.activeMapNodeId = nil
      state.activeMapWave = nil
      state.lives = state.lives - 1
      state.economy.gold = state.economy.gold + math.floor(wdef.goldReward * 0.65)
      state.destinyMod = nil
      state.destinyRolledThisWave = false
      if state.mode ~= "lab" then save.save_run(state.saveSlot, state) end
      return { status = "retry", livesLeft = state.lives }
    end
  end
end

function M.choose_reward(state, meta_state, choice)
  if choice.type == "core" then add_unique(state.cores, choice.id); add_unique(meta_state.discoveredCores, choice.id)
  elseif choice.type == "relic" then
    add_unique(state.relics, choice.id)
    if choice.id == "brass_clock" then state.economy.rerolls = state.economy.rerolls + 1 end
  elseif choice.type == "equipment" then state.inventoryEquipment[#state.inventoryEquipment + 1] = choice.id
  elseif choice.type == "bundle" then state.economy.gold = state.economy.gold + 45; state.economy.rerolls = state.economy.rerolls + 1; state.economy.wildTokens = state.economy.wildTokens + 1; economy.add_bandages(state.economy, 1); meta_state.bandagesCollected = (meta_state.bandagesCollected or 0) + 1
  elseif choice.type == "bandage" then
    economy.add_bandages(state.economy, 3)
    meta_state.bandagesCollected = (meta_state.bandagesCollected or 0) + 3
    meta_state.discoveredBandage = true
    for _, u in ipairs(state.units or {}) do
      local eff = units_mod.compute_effective_stats(u, state.relics)
      u.currentHp = math.min(eff.maxHp, (u.currentHp or eff.maxHp) + math.floor(eff.maxHp * 0.15))
    end
  elseif choice.type == "unit_recruit" then M.summon_unit(state, meta_state, choice.id, "Reward") end

  local done_w = state.wave
  state.rewardChoices = {}
  if state.returnToWorldMap and state.arenaMap then
    state.returnToWorldMap = false
    save.save_run(state.saveSlot, state)
    return { status = "world_map" }
  end
  state.wave = state.wave + 1
  local open_map = (done_w == 2 or done_w == 4 or done_w == 6 or done_w == 8 or done_w == 10 or (state.endless and done_w % 3 == 0))
  if open_map and state.mode ~= "boss_rush" then
    local rsvc = rng_mod.RngService.restore(state.rngSnap)
    state.mapChoices = director.generate_map_choices(rsvc:stream("map"))
    state.rngSnap = rsvc:snapshot()
    save.save_run(state.saveSlot, state)
    return { status = "map" }
  end
  save.save_run(state.saveSlot, state)
  return { status = "prep" }
end

function M.resolve_map_node(state, meta_state, node_id)
  local rsvc = rng_mod.RngService.restore(state.rngSnap)
  local mrng = rsvc:stream("map")
  local msg = ""
  if node_id == "blacksmith" then
    for _, u in ipairs(state.units) do u.bonusStats.attack = u.bonusStats.attack + 6 end
    msg = "Blacksmith: Army +6 ATK!"
  elseif node_id == "shrine" then
    for _, u in ipairs(state.units) do
      u.bonusStats.maxHp = u.bonusStats.maxHp + 30
      u.currentHp = units_mod.compute_effective_stats(u, state.relics).maxHp
    end
    msg = "Shrine: Healed & +30 Max HP!"
  elseif node_id == "merchant" then
    state.shopState = rewards.generate_shop_offers(state, mrng, { discountMult = 0.80, extraSlot = true })
    state.mapChoices = {}
    state.rngSnap = rsvc:snapshot()
    return { status = "shop", msg = "Discounted Merchant Cart!" }
  elseif node_id == "temple" then
    if state.lives > 1 then state.lives = state.lives - 1 else state.fateDebt = state.fateDebt + 0.22 end
    state.economy.gold = state.economy.gold + 40
    local avail = {}
    for cid in pairs(items.CORES) do if not contains(state.cores, cid) then avail[#avail + 1] = cid end end
    if #avail > 0 then
      local cid = mrng:pick(avail)
      state.cores[#state.cores + 1] = cid
      add_unique(meta_state.discoveredCores, cid)
      msg = "Corrupted Temple: " .. items.CORES[cid].name .. " + 40g!"
    else
      msg = "Corrupted Temple: +40g!"
    end
  elseif node_id == "vault" then
    state.economy.gold = state.economy.gold + 65
    state.economy.rerolls = state.economy.rerolls + 1
    state.economy.wildTokens = state.economy.wildTokens + 1
    msg = "Treasure Cave: +65g, +1R, +1 Wild!"
  elseif node_id == "library" then
    local avail = {}
    for cid in pairs(items.CORES) do if not contains(state.cores, cid) then avail[#avail + 1] = cid end end
    if #avail > 0 then
      local cid = mrng:pick(avail)
      state.cores[#state.cores + 1] = cid
      add_unique(meta_state.discoveredCores, cid)
      msg = "Forgotten Library: " .. items.CORES[cid].name .. "!"
    else
      state.economy.essence = state.economy.essence + 2
      msg = "Forgotten Library: +2 Essence!"
    end
  elseif node_id == "nest" then
    local rival = mrng:pick(meta_data.RIVALS)
    state.activeRivalWave = director.build_rival_wave(rival.id, state.wave, state.preferredBiome)
    state.fateDebt = state.fateDebt + 0.14
    state.mapChoices = {}
    state.rngSnap = rsvc:snapshot()
    return { status = "rival", msg = "Elite Duel: " .. rival.name .. "!" }
  else
    -- Mysterious Portal
    local roll = mrng:int(1, 3)
    if roll == 1 then state.economy.wildTokens = state.economy.wildTokens + 2; msg = "Portal: +2 Wild Tokens!"
    elseif roll == 2 then state.economy.gold = state.economy.gold + 55; msg = "Portal: +55 Gold!"
    else
      local eq = mrng:pick({ "flame_blade", "vampiric_fang", "hunters_mark", "mana_crystal" })
      state.inventoryEquipment[#state.inventoryEquipment + 1] = eq
      msg = "Portal: " .. items.EQUIPMENT[eq].name .. "!"
    end
  end
  state.rngSnap = rsvc:snapshot()
  state.mapChoices = {}
  log_msg(state, msg)
  save.save_run(state.saveSlot, state)
  return { status = "prep", msg = msg }
end

-- Astral Gems Exchange (Bosses & Jackpots -> Evolution Boost / Vault Chest)
function M.exchange_gems(state, meta_state, action)
  if action == "evo_boost" then
    local cand = nil
    for _, u in ipairs(state.units or {}) do
      if not u.evolutionId and not u.readyToEvolve then cand = u; break end
    end
    if not cand then return { ok = false, reason = "All units ready or evolved." } end
    if not economy.spend_gems(state.economy, 3) then return { ok = false, reason = "Need 3 Astral Gems." } end
    cand.readyToEvolve = true
    log_msg(state, "Gem Transmute: " .. cand.name .. " ready to Evolve!")
    return { ok = true, msg = cand.name .. " is ready to Evolve!" }
  elseif action == "vault_chest" then
    if not economy.spend_gems(state.economy, 5) then return { ok = false, reason = "Need 5 Astral Gems." } end
    local rsvc = rng_mod.RngService.restore(state.rngSnap)
    local rrng = rsvc:stream("rewards")
    local avail = {}
    for cid in pairs(items.CORES) do if not contains(state.cores, cid) then avail[#avail + 1] = cid end end
    if #avail > 0 then
      local cid = rrng:pick(avail)
      state.cores[#state.cores + 1] = cid
      add_unique(meta_state.discoveredCores, cid)
      state.rngSnap = rsvc:snapshot()
      return { ok = true, msg = "Gem Vault: " .. items.CORES[cid].name .. "!" }
    end
    state.economy.gold = state.economy.gold + 90
    state.rngSnap = rsvc:snapshot()
    return { ok = true, msg = "Gem Vault: +90 Gold!" }
  end
  return { ok = false, reason = "Unknown action." }
end

-- Valor Coins Exchange (Match-3 & Wave Clears -> War Tonic / Squad Heal / Command Banner)
function M.exchange_coins(state, action)
  if action == "heal_all" then
    if not economy.spend_coins(state.economy, 3) then return { ok = false, reason = "Need 3 Valor Coins." } end
    for _, u in ipairs(state.units or {}) do
      u.currentHp = units_mod.compute_effective_stats(u, state.relics).maxHp
    end
    return { ok = true, msg = "Squad healed to 100% HP!" }
  elseif action == "tonic" then
    if not economy.spend_coins(state.economy, 4) then return { ok = false, reason = "Need 4 Valor Coins." } end
    for _, u in ipairs(state.units or {}) do
      u.bonusStats.maxHp = (u.bonusStats.maxHp or 0) + 24
      u.bonusStats.attack = (u.bonusStats.attack or 0) + 6
      u.bonusStats.magicPower = (u.bonusStats.magicPower or 0) + 6
      u.currentHp = units_mod.compute_effective_stats(u, state.relics).maxHp
    end
    return { ok = true, msg = "War Tonic: Squad +24 HP & +6 ATK/MAG!" }
  elseif action == "cap_banner" then
    if (state.armyCap or 6) >= 9 then return { ok = false, reason = "Army Cap already max (9)." } end
    if not economy.spend_coins(state.economy, 8) then return { ok = false, reason = "Need 8 Valor Coins." } end
    state.armyCap = math.min(9, (state.armyCap or 6) + 1)
    return { ok = true, msg = "Command Banner: Army Cap +1!" }
  elseif action == "bandage_pack" then
    if not economy.spend_coins(state.economy, 2) then return { ok = false, reason = "Need 2 Valor Coins." } end
    economy.add_bandages(state.economy, 2)
    return { ok = true, msg = "+2 Health Bandages!" }
  end
  return { ok = false, reason = "Unknown action." }
end

return M
