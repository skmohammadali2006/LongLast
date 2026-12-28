-- Automated 200-Run Balance Simulator (Headless LuaJIT / Lua 5.1)
local run_mgr = require("src.core.run_manager")
local combat_mod = require("src.core.combat")
local rng_mod = require("src.core.rng")
local save = require("src.core.save")
local units_mod = require("src.core.units")
local content = require("src.data.content")

local RUNS = 200
local wave_clears = {}
for w = 1, 12 do wave_clears[w] = 0 end
local total_spins, total_matches, victories = 0, 0, 0

for i = 1, RUNS do
  local meta = save.default_meta()
  local st = run_mgr.new_run({ seed = "SIM-" .. i, commanderId = content.COMMANDER_ORDER[((i - 1) % 6) + 1] }, meta)
  local playing = true
  while playing do
    -- Spin up to 3 times if affordable
    for _ = 1, 3 do
      if st.economy.gold >= st.economy.spinCost and #st.units < st.armyCap then
        run_mgr.spin(st, meta)
      end
    end
    -- Auto-evolve ready units
    for _, u in ipairs(st.units) do
      if u.readyToEvolve and not u.evolutionId then
        units_mod.evolve_unit(u, content.UNITS[u.baseId].evolutions[(i % 2) + 1], st.relics)
      end
    end
    local sim = run_mgr.create_combat(st)
    local r = rng_mod.RngService.restore(st.rngSnap):stream("combat")
    while not sim.done do combat_mod.step_combat(sim, r, combat_mod.DT) end
    local res = run_mgr.finish_combat(st, meta, sim)
    if res.status == "reward" then
      wave_clears[st.wave] = wave_clears[st.wave] + 1
      local pick = st.rewardChoices[1]
      local nx = run_mgr.choose_reward(st, meta, pick)
      if nx.status == "map" and st.mapChoices[1] then
        run_mgr.resolve_map_node(st, meta, st.mapChoices[1].id)
      end
    elseif res.status == "victory" then
      wave_clears[12] = wave_clears[12] + 1
      victories = victories + 1
      playing = false
    elseif res.status == "defeat" then
      playing = false
    elseif res.status == "rival_win" then
      -- continue
    end
  end
  total_spins = total_spins + st.stats.spins
  total_matches = total_matches + st.stats.matches
end

print(string.format("FATEFORGE Balance Simulation (%d runs x 12 waves)", RUNS))
print(string.format("Victory Rate: %.1f%% | Avg Spins/Run: %.1f | Avg Matches/Run: %.1f", (victories / RUNS) * 100, total_spins / RUNS, total_matches / RUNS))
for w = 1, 12 do
  print(string.format("  W%02d clear rate: %.1f%%", w, (wave_clears[w] / RUNS) * 100))
end
