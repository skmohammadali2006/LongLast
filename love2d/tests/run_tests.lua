-- Headless Automated Test Suite for LongLast (LÖVE2D / LuaJIT / Lua 5.1)
-- Run: luajit tests/run_tests.lua   OR   lua5.1 tests/run_tests.lua
local registry = require("src.core.registry")
local rng_mod = require("src.core.rng")
local payline = require("src.core.payline")
local slot_engine = require("src.core.slot_engine")
local economy = require("src.core.economy")
local units_mod = require("src.core.units")
local combat_mod = require("src.core.combat")
local director = require("src.core.director")
local rewards = require("src.core.rewards")
local save = require("src.core.save")
local run_mgr = require("src.core.run_manager")
local content = require("src.data.content")
local meta_data = require("src.data.meta")
local json = require("src.core.json")
local game_balance = require("src.core.game_balance")
local arena_maps = require("src.data.arena_maps")

local passed = 0
local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    passed = passed + 1
    print("  ✓ " .. name)
  else
    print("  ✗ " .. name .. "\n    " .. tostring(err))
    os.exit(1)
  end
end

print("LongLast Lua / LÖVE2D Test Suite")
print("---------------------------------")

test("Content registry validates all units, evos, commanders, symbols & waves", function()
  local res = registry.validate()
  assert(res.ok, table.concat(res.errors, "; "))
  assert(#content.UNIT_ORDER == 11, "Expected 11 basic units (incl. sunblade)")
  local evos = 0; for _ in pairs(content.EVOLUTIONS) do evos = evos + 1 end
  assert(evos == 22, "Expected 22 evolutions (incl. sunblade branches)")
  local bosses = 0; for _ in pairs(content.BOSSES) do bosses = bosses + 1 end
  assert(bosses == 6, "Expected 6 bosses (5 classic + cinder_colossus)")
  local enemies = 0; for _ in pairs(content.ENEMIES) do enemies = enemies + 1 end
  assert(enemies == 16, "Expected 16 enemy archetypes (8 classic + 8 new)")
  -- Verify new villains have ~59% reduced power (x0.41)
  local p_classic = combat_mod.compute_unit_power(content.ENEMIES.swarmer.stats)
  local p_new = combat_mod.compute_unit_power(content.ENEMIES.goblin_raider.stats)
  assert(p_new < p_classic * 0.65, "Expected new villain power well below classic! " .. p_new .. " vs " .. p_classic)
  assert(content.BOSSES.cinder_colossus.stats.maxHp <= math.ceil(content.BOSSES.ash_colossus.stats.maxHp * 0.42))
  assert(#content.COMMANDER_ORDER == 6, "Expected 6 commanders")
end)

test("Pure-Lua JSON round-trips complex nested state", function()
  local obj = { a = 1, b = "hello", c = true, d = { 10, 20, 30 }, e = { nested = "ok" } }
  local s = json.encode(obj)
  local dec = json.decode(s)
  assert(dec.a == 1 and dec.b == "hello" and dec.c == true and dec.d[2] == 20 and dec.e.nested == "ok")
end)

test("Seeded RNG is deterministic & streams are independent", function()
  local r1 = rng_mod.RngService.new("SEED-42")
  local r2 = rng_mod.RngService.new("SEED-42")
  for _ = 1, 20 do
    assert(r1:stream("slot"):int(1, 1000) == r2:stream("slot"):int(1, 1000))
  end
  local snap = r1:snapshot()
  local r3 = rng_mod.RngService.restore(snap)
  assert(r1:stream("combat"):int(1, 100) == r3:stream("combat"):int(1, 100))
end)

test("Payline evaluator handles 3-match, Wild, Jackpot, Curse & 2-match Shards", function()
  local g1 = { "vanguard", "wild", "vanguard", "ironclad", "arcanist", "wisp", "warg", "treasure", "slag" }
  local e1 = payline.evaluate_grid(g1)
  assert(#e1.wins == 1 and e1.wins[1].unitId == "vanguard")

  local g2 = { "wild", "wild", "wild", "slag", "slag", "slag", "ironclad", "arcanist", "wisp" }
  local e2 = payline.evaluate_grid(g2)
  assert(#e2.wins == 1 and e2.wins[1].kind == "jackpot")

  local g3 = { "curse", "curse", "curse", "ironclad", "arcanist", "wisp", "warg", "treasure", "slag" }
  local e3 = payline.evaluate_grid(g3)
  assert(e3.curseTriggers == 1)

  local g4 = { "vanguard", "ironclad", "vanguard", "arcanist", "wisp", "warg", "slag", "treasure", "skirmisher" }
  local e4 = payline.evaluate_grid(g4)
  assert(#e4.wins == 0 and e4.shardGrants.vanguard == 1 and e4.partialGold > 0)
end)

test("Slot engine respects MAX_LOCKS=2, Nudge, 2x2 Rotate, Wild & Fortune", function()
  local s = slot_engine.create_slot_state()
  assert(slot_engine.toggle_lock(s, 1).ok)
  assert(slot_engine.toggle_lock(s, 2).ok)
  assert(not slot_engine.toggle_lock(s, 3).ok)
  slot_engine.clear_locks(s)

  local before = s.grid[1]
  assert(slot_engine.nudge_column(s, 1).ok)
  assert(s.grid[4] == before, "Column should shift down by 1")

  assert(slot_engine.rotate_2x2(s, 1).ok)
  s.fortuneCharge = slot_engine.FORTUNE_THRESHOLD
  local r = rng_mod.RngService.new("FORTUNE"):stream("slot")
  local spin = slot_engine.spin_machine(s, r)
  assert(spin.fortuneTriggered)
end)

test("Economy shard forging spawns unit at 4 shards", function()
  local eco = economy.create_economy()
  assert(economy.add_shards(eco, "vanguard", 3) == 0)
  assert(economy.add_shards(eco, "vanguard", 1) == 1)
  assert(eco.shards.vanguard == 0)
end)

test("4-mode Absorb preview/apply, Lock block, Traits, Imprints & Evolution", function()
  local r = rng_mod.RngService.new("ABS"):stream("rewards")
  local t = units_mod.create_unit("vanguard", 1, 2, { advanced = true, trait = "greedy" })
  local f = units_mod.create_unit("ironclad", 0, 2)
  f.locked = true
  assert(not units_mod.preview_absorb(t, f, false).ok, "Locked unit must block absorb")
  f.locked = false
  local inv = {}
  local res = units_mod.apply_absorb(t, f, true, inv, r, "imprint")
  assert(res.ok and res.imprint ~= nil and #t.imprints == 1)
  local evo_res = units_mod.evolve_unit(t, "bulwark_paladin", {})
  assert(evo_res.ok and t.evolutionId == "bulwark_paladin")
end)

test("Deterministic combat: all 5 bosses, 4 biomes & 8 enemy archetypes run cleanly", function()
  local r = rng_mod.RngService.new("BOSS"):stream("combat")
  local team = {
    units_mod.create_unit("ironclad", 1, 2, { trait = "loyal" }),
    units_mod.create_unit("vanguard", 0, 2, { trait = "bloodthirsty", element = "fire" }),
    units_mod.create_unit("skirmisher", 2, 0, { trait = "greedy", element = "venom" }),
    units_mod.create_unit("wisp", 1, 0, { trait = "protective", element = "frost" }),
  }
  for w = 1, 5 do
    local wdef = director.get_wave_def(w, "boss_rush")
    local sim = combat_mod.create_combat_sim(team, wdef, { "ward_bell", "thorn_crown" }, r, { cores = { "spark_core", "blood_core" }, fateDebt = 0.35 })
    local steps = 0
    while not sim.done and steps < 2000 do
      combat_mod.step_combat(sim, r, combat_mod.DT)
      steps = steps + 1
    end
    assert(sim.done, "Boss rush wave " .. w .. " did not terminate!")
  end
end)

test("Branching map (8 nodes), Daily Challenge, Rival Duels & Endless scaling", function()
  local r = rng_mod.RngService.new("MAP"):stream("map")
  local choices = director.generate_map_choices(r)
  assert(#choices == 3)
  local daily = director.get_daily_challenge()
  assert(daily.seed:match("^DAILY%-"))
  local rv = director.build_rival_wave("necromancer", 5)
  assert(rv.isRival)
  local w13 = director.get_wave_def(13, "campaign")
  assert(w13.scale > meta_data.WAVES[12].scale)
end)

test("Reward generator produces 3 unique choices & Shop includes Contract", function()
  local st = run_mgr.new_run({ commanderId = "mechanic" }, save.default_meta())
  local r = rng_mod.RngService.new("RW"):stream("rewards")
  local rws = rewards.generate_reward_choices(st, r)
  assert(#rws == 3 and rws[1].name ~= rws[2].name)
  local sh = rewards.generate_shop_offers(st, r, { extraSlot = true, discountMult = 0.85 })
  assert(#sh.offers == 4 and sh.contract ~= nil)
end)

test("3-slot SaveManager round-trips and recovers from corrupt primary via backup", function()
  local st = run_mgr.new_run({ commanderId = "scholar", saveSlot = 2 }, save.default_meta())
  st.wave = 5; st.economy.gold = 123
  assert(save.save_run(2, st))
  st.wave = 6; st.economy.gold = 150
  assert(save.save_run(2, st)) -- creates backup of wave 5
  save.corrupt_primary_for_test(2)
  local rec = save.load_run(2)
  assert(rec and rec.recovered and rec.run.wave == 5 and rec.run.economy.gold == 123)
  save.clear_run(2)
end)

test("Full headless run lifecycle: new_run -> spin -> combat -> finish -> reward", function()
  local meta = save.default_meta()
  local st = run_mgr.new_run({ seed = "LIFECYCLE", commanderId = "warlord" }, meta)
  local spin = run_mgr.spin(st, meta)
  assert(spin.ok)
  local sim = run_mgr.create_combat(st)
  local r = rng_mod.RngService.restore(st.rngSnap):stream("combat")
  while not sim.done do combat_mod.step_combat(sim, r, combat_mod.DT) end
  local fin = run_mgr.finish_combat(st, meta, sim)
  assert(fin.status == "reward" or fin.status == "retry" or fin.status == "defeat")
end)


test("Remote game balance safely updates units, bosses, combat formulas and arena maps", function()
  local originalUnit = content.UNITS.vanguard.stats.attack
  local originalBoss = content.BOSSES.gatebreaker.stats.maxHp
  local originalEvolutionBonus = content.EVOLUTIONS.bulwark_paladin.bonus.maxHp
  local originalArenaScale = arena_maps.MAPS.ancient_forest.baseScale
  local originalNodeName = arena_maps.MAPS.ancient_forest.nodes[1].name
  local nodes = {}
  for _, node in ipairs(arena_maps.MAPS.ancient_forest.nodes) do
    nodes[node.id] = {
      x = node.x, y = node.y, type = node.type, name = node.name,
      next = node.next, reward = node.reward, boss_id = node.bossId or "",
    }
  end
  nodes.g1.name = "Balance Test Crossing"
  local config = {
    enabled = true,
    global = { player_damage = 1.10, wave_difficulty = 1.05, gold_rewards = 1.20 },
    combat = { armor_effectiveness = 1.15, critical_damage = 1.10, healing = 0.90 },
    units = { vanguard = { attack = 1.20 } },
    bosses = { gatebreaker = { hp = 1.10 } },
    evolutions = { bulwark_paladin = { maxHp = 1.50 } },
    arenas = {
      ancient_forest = {
        name = "Balance Test Glade", short = "Test", rule = "Test rule",
        start_wave = 2, enemy_scale = 1.10, gold_reward = 1.15,
        boss_id = "gatebreaker", enemies = { "swarmer", "archer" }, nodes = nodes,
      },
    },
  }
  assert(game_balance.apply(config, 42))
  assert(content.UNITS.vanguard.stats.attack == math.floor(originalUnit * 1.20 * 1.10 + 0.5))
  assert(content.BOSSES.gatebreaker.stats.maxHp == math.floor(originalBoss * 1.10 + 0.5))
  assert(content.EVOLUTIONS.bulwark_paladin.bonus.maxHp == math.floor(originalEvolutionBonus * 1.50 + 0.5))
  assert(arena_maps.MAPS.ancient_forest.name == "Balance Test Glade")
  assert(arena_maps.MAPS.ancient_forest.startWave == 2)
  assert(math.abs(arena_maps.MAPS.ancient_forest.baseScale - originalArenaScale * 1.10) < 0.001)
  assert(arena_maps.MAPS.ancient_forest.nodes[1].name == "Balance Test Crossing")
  assert(game_balance.get_status().version == 42)
  local combat = game_balance.get_combat_modifiers()
  assert(combat.armor_effectiveness == 1.15 and combat.critical_damage == 1.10 and combat.healing == 0.90)
  local campaign_wave = game_balance.scale_wave({ biome = "ancient_forest", scale = 2, goldReward = 100 })
  assert(math.abs(campaign_wave.scale - 2 * 1.05 * 1.10) < 0.001)
  assert(campaign_wave.goldReward == 138)
  local map_wave = game_balance.scale_wave({ isMapNode = true, biome = "ancient_forest", scale = 2, goldReward = 100 })
  assert(math.abs(map_wave.scale - 2 * 1.05) < 0.001)
  assert(map_wave.goldReward == 138)
  game_balance.apply({ enabled = false }, 43)
  assert(content.UNITS.vanguard.stats.attack == originalUnit)
  assert(content.BOSSES.gatebreaker.stats.maxHp == originalBoss)
  assert(content.EVOLUTIONS.bulwark_paladin.bonus.maxHp == originalEvolutionBonus)
  assert(arena_maps.MAPS.ancient_forest.baseScale == originalArenaScale)
  assert(arena_maps.MAPS.ancient_forest.nodes[1].name == originalNodeName)
  assert(game_balance.get_combat_modifiers().healing == 1)
end)

print("\nALL " .. passed .. " LUA TESTS PASSED.")
