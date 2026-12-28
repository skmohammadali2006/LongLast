-- FATEFORGE LÖVE2D Complete Screen Router & Immediate-Mode Tabletop UI
local P = require("src.gfx.palette")
local ui_w = require("src.gfx.ui_widgets")
local sprites = require("src.gfx.sprites")
local slot_view = require("src.gfx.slot_view")
local battle_view = require("src.gfx.battle_view")
local audio = require("src.audio.audio_manager")

local content = require("src.data.content")
local items = require("src.data.items")
local emotes_data = require("src.data.emotes")
local meta_data = require("src.data.meta")
local registry = require("src.core.registry")
local slot_engine = require("src.core.slot_engine")
local economy = require("src.core.economy")
local units_mod = require("src.core.units")
local combat_mod = require("src.core.combat")
local director = require("src.core.director")
local rewards = require("src.core.rewards")
local save = require("src.core.save")
local run_mgr = require("src.core.run_manager")
local rng_mod = require("src.core.rng")

local M = {}

local VW, VH = 960, 540

local ctx = {
  screen = "splash", -- splash | menu | prep | combat | results
  splashTimer = 1.0,
  meta = nil,
  state = nil,
  combatSim = nil,
  combatAccum = 0,
  speed = 1,
  modal = nil,
  paused = false,
  selectedUid = nil,
  absorbMode = false,
  wildMode = false,
  nudgeMode = false,
  rotateMode = false,
  menuMode = "campaign",
  menuCmd = "warlord",
  menuSlot = 1,
  codexTab = "units",
  codexSel = "vanguard",
  synPage = 1,
  confirmReset = false,
  emoteOpen = false,
  reportsTab = "last",
  leverDragging = false,
  leverStartY = 0,
  toast = nil,
  toastTimer = 0,
  ui = { mx = 0, my = 0, hits = {} },
  sv = nil,
  bv = nil,
  previewUnits = {},
}

local function notify(msg, dur)
  ctx.toast = msg
  ctx.toastTimer = dur or 2.0
end

local function has(list, id)
  for _, v in ipairs(list or {}) do if v == id then return true end end
  return false
end

function M.init()
  local check = registry.validate()
  if not check.ok then
    print("Content registry warnings:")
    for _, e in ipairs(check.errors) do print("  - " .. e) end
  end
  ctx.meta = save.load_meta()
  audio.init(ctx.meta.settings)
  ctx.sv = slot_view.new()
  ctx.bv = battle_view.new()
  ctx.previewUnits = {
    units_mod.create_unit("ironclad", 0, 2),
    units_mod.create_unit("vanguard", 1, 2),
    units_mod.create_unit("skirmisher", 2, 0),
    units_mod.create_unit("arcanist", 0, 0),
  }
end

local function start_new_run()
  ctx.state = run_mgr.new_run({
    mode = ctx.menuMode,
    commanderId = ctx.menuCmd,
    saveSlot = ctx.menuSlot,
  }, ctx.meta)
  ctx.selectedUid = ctx.state.units[1] and ctx.state.units[1].uid or nil
  ctx.absorbMode, ctx.wildMode, ctx.nudgeMode, ctx.rotateMode = false, false, false, false
  ctx.modal = nil; ctx.paused = false; ctx.combatSim = nil
  ctx.screen = "prep"
  save.save_run(ctx.state.saveSlot, ctx.state)
  audio.play("click")
end

local function load_saved_slot(slot)
  local loaded = save.load_run(slot)
  if not loaded then notify("Slot " .. slot .. " is empty."); return end
  ctx.state = loaded.run
  units_mod.sync_uid_counter(ctx.state.units)
  ctx.selectedUid = ctx.state.units[1] and ctx.state.units[1].uid or nil
  ctx.modal = nil; ctx.paused = false; ctx.combatSim = nil
  ctx.screen = "prep"
  if ctx.state.rewardChoices and #ctx.state.rewardChoices > 0 then ctx.modal = { type = "reward" }
  elseif ctx.state.mapChoices and #ctx.state.mapChoices > 0 then ctx.modal = { type = "map" } end
  audio.play("click")
  notify("Loaded Slot " .. slot .. " (W" .. ctx.state.wave .. ")")
end

local function do_spin()
  if ctx.screen ~= "prep" or ctx.sv.spinning or ctx.modal then return end
  local cmd = content.COMMANDERS[ctx.state.commanderId] or content.COMMANDERS.warlord
  local locks = 0
  for i = 1, 9 do if ctx.state.slot.locks[i] then locks = locks + 1 end end
  local cost = ctx.state.economy.spinCost + locks * cmd.lockCost
  if ctx.state.economy.gold < cost then notify("Need " .. cost .. "g to spin!"); return end
  audio.play("spin")
  slot_view.trigger_spin(ctx.sv, function()
    local res = run_mgr.spin(ctx.state, ctx.meta)
    if res.ok then
      if #res.evaluation.wins > 0 then
        slot_view.trigger_sparks(ctx.sv, res.evaluation.matchedCells, 10, 48, 250, 224)
        audio.play(res.evaluation.wins[1].kind == "jackpot" and "jackpot" or "match")
        if res.spawned and #res.spawned > 0 then
          battle_view.trigger_beam(ctx.bv, 480, res.spawned[1].advanced and P.sky or P.gold)
        end
      end
      if res.fortuneTriggered then notify("Fortune Spin: Wild Guaranteed!") end
      save.save_run(ctx.state.saveSlot, ctx.state)
    end
  end)
end

local function get_active_units()
  if not ctx.state or not ctx.state.units then return {} end
  local pool = {}
  for _, u in ipairs(ctx.state.units) do if not u.benched then pool[#pool + 1] = u end end
  if #pool == 0 and #ctx.state.units > 0 then pool[1] = ctx.state.units[1] end
  local lim = ctx.state.deployLimit
  if type(lim) == "number" and lim >= 1 and lim < #pool then
    local out = {}
    for i = 1, lim do out[i] = pool[i] end
    return out
  end
  return pool
end

local function set_deploy_limit(lim)
  if not ctx.state then return end
  if not lim or lim >= #ctx.state.units then
    ctx.state.deployLimit = nil
    for _, u in ipairs(ctx.state.units) do u.benched = false end
    notify("ALL " .. #ctx.state.units .. " heroes set to fight!")
  else
    ctx.state.deployLimit = math.max(1, math.min(#ctx.state.units, lim))
    local unb = 0
    for _, u in ipairs(ctx.state.units) do if not u.benched then unb = unb + 1 end end
    for _, u in ipairs(ctx.state.units) do
      if unb >= ctx.state.deployLimit then break end
      if u.benched then u.benched = false; unb = unb + 1 end
    end
    notify(ctx.state.deployLimit .. " hero(es) fighting · rest benched")
  end
  audio.play("click")
  save.save_run(ctx.state.saveSlot, ctx.state)
end

local function tag_in_reserve(in_unit, mode)
  if ctx.screen ~= "combat" or not ctx.combatSim or ctx.combatSim.done then return end
  local ok, res
  if mode == "deploy" then
    ok, res = combat_mod.deploy_reserve_ally(ctx.combatSim, in_unit, ctx.state.relics)
  else
    ok, res = combat_mod.swap_ally(ctx.combatSim, ctx.selectedUid, in_unit, ctx.state.relics)
  end
  if not ok then notify(res); return end
  ctx.selectedUid = in_unit.uid
  audio.play("evolve")
  local px, py = battle_view.cell_center(280, 54, 606, 278, res.x, res.y)
  battle_view.burst(ctx.bv, px, py, P.jade, 12)
  notify(in_unit.name .. " tagged in!")
end

local function start_combat()
  if ctx.screen ~= "prep" or ctx.sv.spinning or #ctx.state.units == 0 then return end
  ctx.absorbMode, ctx.wildMode, ctx.nudgeMode, ctx.rotateMode = false, false, false, false
  ctx.emoteOpen = false
  ctx.modal = nil; ctx.paused = false
  local full_units = ctx.state.units
  ctx.state.units = get_active_units()
  ctx.combatSim = run_mgr.create_combat(ctx.state)
  ctx.state.units = full_units
  ctx.combatAccum = 0
  local wdef = run_mgr.current_wave_def(ctx.state)
  if wdef.isBoss then audio.set_track("boss"); audio.play("boss") else audio.set_track("combat"); audio.play("click") end
  ctx.screen = "combat"
end

local function drain_events()
  if not ctx.combatSim then return end
  local bx, by, bw, bh = 280, 54, 606, 278
  while #ctx.combatSim.events > 0 do
    local ev = table.remove(ctx.combatSim.events, 1)
    local px, py = battle_view.cell_center(bx, by, bw, bh, ev.x or 2, ev.y or 1)
    if ev.type == "dmg" then
      battle_view.popup(ctx.bv, px, py, ev.crit and (ev.amount .. "!!") or ("-" .. ev.amount), ev.crit and P.gold or ev.color, ev.crit)
      battle_view.add_fire(ctx.bv, px, py, 2.8)
      if ev.crit then
        ctx.bv.shake = 5
        battle_view.add_fire_blast(ctx.bv, px, py, 36)
        battle_view.add_lightning(ctx.bv, px, py - 10, px, py + 8, P.violet)
        battle_view.add_laser(ctx.bv, 310, py, px, py, P.crimson)
        audio.play("crit")
      else audio.play("hit") end
    elseif ev.type == "heal" then
      battle_view.popup(ctx.bv, px, py, "+" .. ev.amount, P.jade, false)
      audio.play("heal")
    elseif ev.type == "death" then
      battle_view.add_fire_blast(ctx.bv, px, py, 44)
      battle_view.burst(ctx.bv, px, py, ev.color, 12)
      battle_view.add_fire(ctx.bv, px, py, 3.6)
      battle_view.add_gem(ctx.bv, px, py)
      ctx.bv.shake = 4
    elseif ev.type == "shockwave" then
      battle_view.add_fire_blast(ctx.bv, px, py, 60)
      battle_view.add_pillar(ctx.bv, px, py, P.crimson)
      audio.play("fireball")
      ctx.bv.shake = 9
    elseif ev.type == "banner" or ev.type == "telegraph" then
      notify(ev.text, 2.2)
      audio.play("boss")
    elseif ev.type == "corrupt_reel" then
      local open = {}
      for i = 1, 9 do if not ctx.state.slot.locks[i] and ctx.state.slot.grid[i] ~= "slag" then open[#open + 1] = i end end
      if #open > 0 then
        local rsvc = rng_mod.RngService.restore(ctx.state.rngSnap)
        local pick = rsvc:stream("enemies"):pick(open)
        ctx.state.rngSnap = rsvc:snapshot()
        ctx.state.slot.grid[pick] = "slag"
        notify("Reel corrupted to Ash Slag!")
      end
    end
  end
end

function M.update(dt)
  if ctx.toastTimer > 0 then
    ctx.toastTimer = math.max(0, ctx.toastTimer - dt)
    if ctx.toastTimer == 0 then ctx.toast = nil end
  end
  if ctx.screen == "splash" then
    ctx.splashTimer = ctx.splashTimer - dt
    if ctx.splashTimer <= 0 then ctx.screen = "menu"; audio.set_track("menu"); audio.apply_volume() end
    return
  end

  if ctx.sv and not ctx.paused then slot_view.update(ctx.sv, dt) end
  if ctx.bv and not ctx.paused then
    ctx.bv.shakeEnabled = ctx.meta.settings.shakeEnabled ~= false
    ctx.bv.popupsEnabled = ctx.meta.settings.showPopups ~= false
    battle_view.update(ctx.bv, dt, ctx.meta.settings.shakeEnabled ~= false)
  end

  if ctx.screen == "combat" and ctx.combatSim and not ctx.paused then
    ctx.combatAccum = ctx.combatAccum + dt * ctx.speed
    local rsvc = rng_mod.RngService.restore(ctx.state.rngSnap)
    local crng = rsvc:stream("combat")
    while ctx.combatAccum >= combat_mod.DT and not ctx.combatSim.done do
      combat_mod.step_combat(ctx.combatSim, crng, combat_mod.DT)
      ctx.combatAccum = ctx.combatAccum - combat_mod.DT
    end
    ctx.state.rngSnap = rsvc:snapshot()
    drain_events()
    if ctx.combatSim.done then
      local outcome = ctx.combatSim.outcome
      local total_dmg = 0
      local units_rep = {}
      for _, a in ipairs(ctx.combatSim.allies or {}) do
        local d = math.floor(a.damageDealt or 0)
        total_dmg = total_dmg + d
        units_rep[#units_rep + 1] = { name = a.name, damage = d }
      end
      save.save_battle_report({
        wave = ctx.state.wave,
        mode = ctx.state.mode or "campaign",
        outcome = outcome,
        duration = tonumber(string.format("%.1f", ctx.combatSim.time or 0)),
        totalDmg = total_dmg,
        units = units_rep,
      })
      local res = run_mgr.finish_combat(ctx.state, ctx.meta, ctx.combatSim)
      if res.status == "victory" then audio.set_track("menu"); audio.play("victory"); ctx.screen = "results"
      elseif res.status == "defeat" then audio.set_track("menu"); audio.play("defeat"); ctx.screen = "results"
      elseif res.status == "reward" then audio.set_track("prep"); audio.play("match"); ctx.screen = "prep"; ctx.modal = { type = "reward" }
      elseif res.status == "lab_clear" then audio.set_track("prep"); notify("Lab clear in " .. string.format("%.1fs", res.time)); ctx.screen = "prep"
      elseif res.status == "rival_win" then audio.set_track("prep"); notify("Rival defeated! +Essence"); audio.play("match"); ctx.screen = "prep"
      else audio.set_track("prep"); notify("Wave failed · " .. res.livesLeft .. " lives left"); audio.play("defeat"); ctx.screen = "prep" end
    end
  end
end

local function handle_cell_click(idx)
  if ctx.screen ~= "prep" or ctx.sv.spinning then return end
  if ctx.rotateMode then
    local tl = (idx == 1 or idx == 2 or idx == 4 or idx == 5) and idx or (idx == 3 and 2) or (idx >= 7 and 4) or 5
    local res = run_mgr.rotate(ctx.state, ctx.meta, tl)
    if res.ok then audio.play("spin"); notify("Rotated 2×2!") else notify(res.reason) end
    ctx.rotateMode = false
  elseif ctx.nudgeMode then
    local res = run_mgr.nudge(ctx.state, ctx.meta, idx)
    if res.ok then audio.play("spin"); notify("Nudged Col " .. res.col) else notify(res.reason) end
    ctx.nudgeMode = false
  elseif ctx.wildMode then
    local res = run_mgr.convert_wild(ctx.state, ctx.meta, idx)
    if res.ok then audio.play("match"); notify("Converted to Wild!") else notify(res.reason) end
    ctx.wildMode = false
  else
    local res = slot_engine.toggle_lock(ctx.state.slot, idx)
    if res.ok then audio.play("click"); notify(res.locked and "Symbol Locked" or "Unlocked") else notify(res.reason) end
  end
end

local function handle_board_click(row, col)
  if ctx.screen ~= "prep" then return end
  local occ = nil
  for _, u in ipairs(ctx.state.units) do
    if u.row == row and u.col == col then occ = u; break end
  end
  if ctx.absorbMode and ctx.selectedUid then
    if not occ then notify("Tap another unit to absorb."); return end
    if occ.uid == ctx.selectedUid then ctx.absorbMode = false; return end
    local tgt = nil
    for _, u in ipairs(ctx.state.units) do if u.uid == ctx.selectedUid then tgt = u end end
    local prev = units_mod.preview_absorb(tgt, occ, has(ctx.state.cores, "forge_core"))
    if not prev.ok then notify(prev.reason); return end
    ctx.modal = { type = "absorb", target = tgt, fodder = occ, preview = prev }
    return
  end
  if occ then ctx.selectedUid = occ.uid; audio.play("click"); return end
  if col <= 2 and ctx.selectedUid then
    for _, u in ipairs(ctx.state.units) do
      if u.uid == ctx.selectedUid then u.row = row; u.col = col; audio.play("click"); break end
    end
  end
end

local function draw_modal()
  local m = ctx.modal
  if not m then return end
  love.graphics.setColor(0.08, 0.06, 0.08, 0.78)
  love.graphics.rectangle("fill", 0, 0, VW, VH)
  -- Block click-through behind modal
  ui_w.hitbox(ctx.ui, "modal_bg", 0, 0, VW, VH, function() end)

  local mw, mh = 640, 390
  local mx, my = (VW - mw) / 2, (VH - mh) / 2
  ui_w.parch_panel(mx, my, mw, mh, false)
  love.graphics.setColor(P.ink)

  if m.type == "reward" then
    love.graphics.printf("WAVE " .. ctx.state.wave .. " CLEARED — CHOOSE REWARD", mx, my + 16, mw, "center")
    for i, c in ipairs(ctx.state.rewardChoices or {}) do
      local cx = mx + 24 + (i - 1) * 204
      ui_w.rect_bevel(cx, my + 58, 184, 240, { 0.96, 0.93, 0.82, 1 }, { 1, 0.99, 0.94, 1 }, P.parchShade, P.plumDark)
      local img = sprites.get(c.type == "unit_recruit" and c.id or c.type == "core" and c.id or c.type == "relic" and c.id or "coin")
      love.graphics.setColor(1, 1, 1); love.graphics.draw(img, cx + 70, my + 78, 0, 3.6, 3.6)
      love.graphics.setColor(P.inkSoft); love.graphics.printf(string.upper(c.type .. " · " .. c.rarity), cx + 6, my + 134, 172, "center")
      love.graphics.setColor(P.ink); love.graphics.printf(c.name, cx + 6, my + 158, 172, "center")
      love.graphics.setColor(P.inkSoft); love.graphics.printf(c.desc, cx + 10, my + 190, 164, "center")
      ui_w.button(ctx.ui, "rw_" .. i, cx + 22, my + 256, 140, 28, "SELECT", { style = "gold", onClick = function()
        audio.play("click")
        local r = run_mgr.choose_reward(ctx.state, ctx.meta, c)
        ctx.modal = (r.status == "map") and { type = "map" } or nil
      end })
    end
    ui_w.button(ctx.ui, "rw_skip", mx + mw - 140, my + mh - 46, 120, 30, "Skip (+20g)", { style = "parch", onClick = function()
      ctx.state.economy.gold = ctx.state.economy.gold + 20
      local r = run_mgr.choose_reward(ctx.state, ctx.meta, { type = "skip" })
      ctx.modal = (r.status == "map") and { type = "map" } or nil
    end })

  elseif m.type == "map" then
    love.graphics.printf("WORLD MAP — CHOOSE YOUR ROUTE", mx, my + 16, mw, "center")
    for i, node in ipairs(ctx.state.mapChoices or {}) do
      local cx = mx + 24 + (i - 1) * 204
      ui_w.rect_bevel(cx, my + 60, 184, 240, { 0.96, 0.93, 0.82, 1 }, { 1, 0.99, 0.94, 1 }, P.parchShade, P.plumDark)
      love.graphics.setColor(node.color); love.graphics.printf(node.tag, cx + 8, my + 82, 168, "center")
      love.graphics.setColor(P.ink); love.graphics.printf(node.name, cx + 8, my + 114, 168, "center")
      love.graphics.setColor(P.inkSoft); love.graphics.printf(node.desc, cx + 12, my + 158, 160, "center")
      ui_w.button(ctx.ui, "mp_" .. i, cx + 22, my + 250, 140, 28, "ENTER", { style = "gold", onClick = function()
        local res = run_mgr.resolve_map_node(ctx.state, ctx.meta, node.id)
        notify(res.msg)
        if res.status == "shop" then ctx.modal = { type = "shop" }
        else ctx.modal = nil end
        audio.play(res.status == "rival" and "boss" or "match")
      end })
    end

  elseif m.type == "shop" then
    local sh = ctx.state.shopState
    -- Warm Blacksmith / Forgekeeper tavern counter strip
    ui_w.rect_bevel(mx + 24, my + 8, mw - 48, 36, { 0.25, 0.17, 0.14, 1 }, { 0.45, 0.30, 0.22, 1 }, P.plumDark, P.plumDark)
    love.graphics.setColor(0.96, 0.72, 0.30); love.graphics.rectangle("fill", mx + 38, my + 16, 18, 20)
    love.graphics.setColor(0.91, 0.75, 0.59); love.graphics.rectangle("fill", mx + 41, my + 12, 12, 8)
    love.graphics.setColor(P.goldLight); love.graphics.printf("FORGE SHOP  ·  Gold: " .. ctx.state.economy.gold .. "g  ·  Essence: " .. (ctx.state.economy.essence or 0), mx + 64, my + 18, mw - 98, "left")
    local cols = #(sh.offers)
    local cw = math.min(180, math.floor((mw - 60) / math.max(1, cols)) - 10)
    for i, o in ipairs(sh.offers) do
      local cx = mx + 24 + (i - 1) * (cw + 12)
      ui_w.rect_bevel(cx, my + 52, cw, 196, { 0.96, 0.93, 0.82, 1 }, { 1, 0.99, 0.94, 1 }, P.parchShade, P.plumDark)
      love.graphics.setColor(P.ink); love.graphics.printf(o.name, cx + 6, my + 70, cw - 12, "center")
      love.graphics.setColor(P.inkSoft); love.graphics.printf(o.desc, cx + 8, my + 104, cw - 16, "center")
      ui_w.button(ctx.ui, "buy_" .. i, cx + 14, my + 206, cw - 28, 28, o.bought and "SOLD" or (o.cost .. "g"), {
        style = "gold", disabled = o.bought or ctx.state.economy.gold < o.cost,
        onClick = function()
          if economy.spend_gold(ctx.state.economy, o.cost) then
            o.bought = true
            if o.type == "core" then ctx.state.cores[#ctx.state.cores + 1] = o.id
            elseif o.type == "relic" then ctx.state.relics[#ctx.state.relics + 1] = o.id
            elseif o.type == "equipment" then ctx.state.inventoryEquipment[#ctx.state.inventoryEquipment + 1] = o.id
            elseif o.type == "nudge" then ctx.state.economy.nudges = (ctx.state.economy.nudges or 0) + 2 end
            audio.play("match"); notify("Bought " .. o.name)
          end
        end,
      })
    end
    local ct = ctx.state.pendingContract or sh.contract
    if ct and not ct.accepted then
      ui_w.rect_bevel(mx + 24, my + 264, mw - 48, 56, { 0.92, 0.88, 0.74, 1 }, P.parchLight, P.parchShade, P.plumDark)
      love.graphics.setColor(P.ink); love.graphics.print(ct.name .. " — " .. ct.desc, mx + 36, my + 276)
      ui_w.button(ctx.ui, "ct_buy", mx + mw - 180, my + 286, 76, 26, ct.cost .. "g", { style = "gold", disabled = ctx.state.economy.gold < ct.cost, onClick = function()
        if economy.spend_gold(ctx.state.economy, ct.cost) then
          ct.accepted = true; ctx.state.pendingContract = nil
          run_mgr.summon_unit(ctx.state, ctx.meta, ct.unitId, "Contract", true)
          audio.play("evolve"); notify("Contract Recruited!")
        end
      end })
      ui_w.button(ctx.ui, "ct_lat", mx + mw - 98, my + 286, 64, 26, "Later", { style = "parch", onClick = function()
        ctx.state.pendingContract = ct; sh.contract = nil; notify("Saved Contract.")
      end })
    end
    ui_w.button(ctx.ui, "sh_rr", mx + 24, my + mh - 44, 130, 30, "Reroll (1 Ess)", { style = "sky", disabled = (ctx.state.economy.essence or 0) < 1, onClick = function()
      ctx.state.economy.essence = ctx.state.economy.essence - 1
      local rsvc = rng_mod.RngService.restore(ctx.state.rngSnap)
      ctx.state.shopState = rewards.generate_shop_offers(ctx.state, rsvc:stream("rewards"), { extraSlot = has(ctx.meta.unlocks, "shop_slot"), discountMult = has(ctx.meta.unlocks, "shop_discount") and 0.85 or 1.0 })
      ctx.state.rngSnap = rsvc:snapshot(); audio.play("spin")
    end })
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Close", { style = "gold", onClick = function() ctx.modal = nil end })

  elseif m.type == "absorb" then
    local g = m.preview.gain
    love.graphics.printf("ABSORB " .. m.fodder.name .. " INTO " .. m.target.name, mx, my + 16, mw, "center")
    love.graphics.setColor(P.crimson); love.graphics.printf("LOSES: " .. m.fodder.name .. (m.preview.losesEquip and " (equipment returned to bag)" or ""), mx, my + 40, mw, "center")
    local modes = {
      { id = "stats",   name = "1. Pure Stats",    desc = "+55% stats (+" .. math.floor(g.maxHp * 1.55) .. " HP, +" .. math.floor(g.attack * 1.55) .. " ATK)" },
      { id = "imprint", name = "2. Roll Imprint",  desc = "Gain passive Imprint + base stats (+" .. g.maxHp .. " HP)." },
      { id = "element", name = "3. Affinity",      desc = "Imbue Fire (Burn), Frost (Chill), or Venom (Poison)." },
      { id = "evolve",  name = "4. Unlock Evo",    desc = "Unlocks branching Evolution choice right away!" },
    }
    for i, md in ipairs(modes) do
      local bx = mx + 24 + ((i - 1) % 2) * 304
      local by = my + 74 + math.floor((i - 1) / 2) * 114
      ui_w.rect_bevel(bx, by, 288, 98, { 0.96, 0.93, 0.82, 1 }, P.parchLight, P.parchShade, P.plumDark)
      love.graphics.setColor(P.ink); love.graphics.print(md.name, bx + 12, by + 10)
      love.graphics.setColor(P.inkSoft); love.graphics.printf(md.desc, bx + 12, by + 34, 264, "left")
      ui_w.button(ctx.ui, "ab_" .. md.id, bx + 170, by + 64, 104, 24, "CONFIRM", { style = "gold", onClick = function()
        local rsvc = rng_mod.RngService.restore(ctx.state.rngSnap)
        local res = units_mod.apply_absorb(m.target, m.fodder, has(ctx.state.cores, "forge_core"), ctx.state.inventoryEquipment, rsvc:stream("rewards"), md.id)
        ctx.state.rngSnap = rsvc:snapshot()
        if res.ok then
          for k, u in ipairs(ctx.state.units) do if u.uid == m.fodder.uid then table.remove(ctx.state.units, k); break end end
          ctx.state.stats.absorbs = ctx.state.stats.absorbs + 1
          ctx.absorbMode = false
          audio.play("evolve")
          notify(res.imprint and ("Imprint: " .. res.imprint.name) or res.element and ("Affinity: " .. res.element.name) or "Absorbed!")
          ctx.modal = (m.target.readyToEvolve and not m.target.evolutionId) and { type = "evolve", unit = m.target } or nil
        end
      end })
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Cancel", { style = "parch", onClick = function() ctx.modal = nil end })

  elseif m.type == "evolve" then
    local u = m.unit
    local branches = content.UNITS[u.baseId].evolutions
    love.graphics.printf("EVOLVE " .. u.name, mx, my + 16, mw, "center")
    for i, eid in ipairs(branches) do
      local ev = content.EVOLUTIONS[eid]
      local bx = mx + 52 + (i - 1) * 282
      ui_w.rect_bevel(bx, my + 60, 254, 250, { 0.96, 0.93, 0.82, 1 }, P.parchLight, P.parchShade, P.plumDark)
      love.graphics.setColor(1, 1, 1); love.graphics.draw(sprites.get(ev.id), bx + 104, my + 80, 0, 3.6, 3.6)
      love.graphics.setColor(P.ink); love.graphics.printf(ev.name, bx + 10, my + 138, 234, "center")
      love.graphics.setColor(P.inkSoft); love.graphics.printf(ev.branch, bx + 10, my + 160, 234, "center")
      love.graphics.printf(ev.ability.name .. ": " .. ev.ability.desc, bx + 12, my + 190, 230, "center")
      ui_w.button(ctx.ui, "ev_" .. i, bx + 48, my + 264, 158, 30, "EVOLVE", { style = "gold", onClick = function()
        units_mod.evolve_unit(u, ev.id, ctx.state.relics)
        ctx.state.stats.evolutions = ctx.state.stats.evolutions + 1
        ctx.meta.totalEvolutions = (ctx.meta.totalEvolutions or 0) + 1
        save.save_meta(ctx.meta)
        audio.play("evolve"); ctx.modal = nil
        battle_view.trigger_beam(ctx.bv, 480, P.gold)
        notify("Evolved into " .. ev.name .. "!")
      end })
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Later", { style = "parch", onClick = function() ctx.modal = nil end })

  elseif m.type == "odds" then
    local tbl = slot_engine.get_probability_table(ctx.state.slot, { hasLuckyGear = has(ctx.state.relics, "lucky_gear"), hasDominion = has(ctx.state.cores, "dominion_core") })
    love.graphics.printf("PROBABILITY LENS  (Single-Line Match: " .. string.format("%.1f%%", tbl.singleLineWinPct) .. ")", mx, my + 14, mw, "center")
    for i, e in ipairs(tbl.entries) do
      local col_i = (i - 1) % 2
      local row_i = math.floor((i - 1) / 2)
      local rx, ry = mx + 28 + col_i * 304, my + 50 + row_i * 44
      love.graphics.setColor(e.color); love.graphics.rectangle("fill", rx, ry + 2, 12, 12)
      love.graphics.setColor(P.ink); love.graphics.print(e.name .. " (" .. e.category .. ")", rx + 18, ry)
      love.graphics.setColor(P.inkSoft); love.graphics.print(string.format("%.1f%%", e.pct), rx + 230, ry)
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Done", { style = "gold", onClick = function() ctx.modal = nil end })

  elseif m.type == "debt" then
    love.graphics.printf("FATE DEBT  (Current: " .. math.floor(ctx.state.fateDebt * 100) .. "%  ·  30%+ Spawns Hunter)", mx, my + 16, mw, "center")
    for i, p in ipairs(meta_data.DEBT_PACTS) do
      local bx = mx + 24 + ((i - 1) % 2) * 304
      local by = my + 58 + math.floor((i - 1) / 2) * 124
      ui_w.rect_bevel(bx, by, 288, 108, { 0.96, 0.93, 0.82, 1 }, P.parchLight, P.parchShade, P.plumDark)
      love.graphics.setColor(P.crimson); love.graphics.print(p.name, bx + 12, by + 12)
      love.graphics.setColor(P.inkSoft); love.graphics.printf(p.desc, bx + 12, by + 36, 264, "left")
      ui_w.button(ctx.ui, "dp_" .. p.id, bx + 170, by + 72, 104, 26, "BORROW", { style = "crimson", onClick = function()
        run_mgr.take_debt_pact(ctx.state, p.id); audio.play("boss"); ctx.modal = nil
      end })
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Close", { style = "parch", onClick = function() ctx.modal = nil end })

  elseif m.type == "destiny" then
    love.graphics.printf("DESTINY ENGINE  (15g per Wave Modifier)", mx, my + 16, mw, "center")
    for i, dm in ipairs(meta_data.DESTINY_MODS) do
      local bx = mx + 24 + ((i - 1) % 2) * 304
      local by = my + 52 + math.floor((i - 1) / 2) * 86
      ui_w.rect_bevel(bx, by, 288, 72, ctx.state.destinyMod == dm.id and { 1, 0.94, 0.68, 1 } or { 0.96, 0.93, 0.82, 1 }, P.parchLight, P.parchShade, P.plumDark)
      love.graphics.setColor(P.ink); love.graphics.print(dm.name, bx + 10, by + 8)
      love.graphics.setColor(P.inkSoft); love.graphics.printf(dm.desc, bx + 10, by + 28, 268, "left")
    end
    ui_w.button(ctx.ui, "dst_roll", mx + 24, my + mh - 44, 130, 30, "Roll (15g)", { style = "gold", disabled = ctx.state.destinyRolledThisWave or ctx.state.economy.gold < 15, onClick = function()
      local res = run_mgr.roll_destiny(ctx.state); if res.ok then audio.play("match"); notify("Destiny: " .. res.mod.name) end
    end })
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Close", { style = "parch", onClick = function() ctx.modal = nil end })

  elseif m.type == "codex" then
    love.graphics.printf("COLLECTION & SYNERGY BOOK", mx, my + 12, mw, "center")
    local tabs = { { "units", "Units" }, { "bosses", "Bosses" }, { "cores", "Cores" }, { "synergies", "Synergies" }, { "trophies", "Trophies" } }
    for i, t in ipairs(tabs) do
      ui_w.button(ctx.ui, "ct_" .. t[1], mx + 24 + (i - 1) * 116, my + 38, 108, 24, t[2], { active = ctx.codexTab == t[1], style = "parch", onClick = function() ctx.codexTab = t[1]; audio.play("click") end })
    end
    ui_w.rect_bevel(mx + 24, my + 70, mw - 48, 264, { 0.96, 0.93, 0.82, 1 }, P.parchLight, P.parchShade, P.plumDark)
    love.graphics.setColor(P.ink)
    if ctx.codexTab == "units" then
      local found = 0
      for i, uid in ipairs(content.UNIT_ORDER) do
        local u = content.UNITS[uid]
        local disc = has(ctx.meta.discoveredUnits, uid)
        if disc then found = found + 1 end
        local rx, ry = mx + 36 + ((i - 1) % 2) * 290, my + 82 + math.floor((i - 1) / 2) * 48
        if disc then
          love.graphics.setColor(1, 1, 1); love.graphics.draw(sprites.get(uid), rx, ry, 0, 2.4, 2.4)
          love.graphics.setColor(P.ink); love.graphics.print(u.name .. " (" .. u.role .. ")", rx + 36, ry + 2)
          love.graphics.setColor(P.inkSoft); love.graphics.print(u.ability.name, rx + 36, ry + 18)
        else
          love.graphics.setColor(0.18, 0.14, 0.18, 0.85); love.graphics.draw(sprites.get(uid), rx, ry, 0, 2.4, 2.4)
          love.graphics.setColor(P.inkSoft); love.graphics.print("??? (" .. u.role .. ")", rx + 36, ry + 2)
          love.graphics.print("Summon in battle to discover", rx + 36, ry + 18)
        end
      end
      love.graphics.setColor(P.inkSoft); love.graphics.print("Discovered: " .. found .. "/" .. #content.UNIT_ORDER, mx + 24, my + mh - 40)
    elseif ctx.codexTab == "bosses" then
      local b_list = { "gatebreaker", "reel_eater", "ash_colossus", "mirror_queen", "time_warden" }
      for i, bid in ipairs(b_list) do
        local b = content.BOSSES[bid]
        local ry = my + 82 + (i - 1) * 48
        love.graphics.setColor(1, 1, 1); love.graphics.draw(sprites.get(bid), mx + 36, ry, 0, 2.4, 2.4)
        love.graphics.setColor(P.ink); love.graphics.print(b.name, mx + 76, ry + 2)
        love.graphics.setColor(P.inkSoft); love.graphics.print(b.desc, mx + 76, ry + 18)
      end
    elseif ctx.codexTab == "cores" then
      local idx = 0
      for _, c in pairs(items.CORES) do
        local rx, ry = mx + 36 + (idx % 2) * 290, my + 82 + math.floor(idx / 2) * 48
        love.graphics.setColor(c.color); love.graphics.rectangle("fill", rx, ry + 4, 10, 10)
        love.graphics.setColor(P.ink); love.graphics.print(c.name, rx + 16, ry)
        love.graphics.setColor(P.inkSoft); love.graphics.printf(c.desc, rx + 16, ry + 15, 256, "left")
        idx = idx + 1
      end
    elseif ctx.codexTab == "synergies" then
      local per_page = 10
      local max_page = math.max(1, math.ceil(#meta_data.SYNERGIES / per_page))
      local pg = math.min(max_page, math.max(1, ctx.synPage or 1))
      local start_i = (pg - 1) * per_page + 1
      local end_i = math.min(#meta_data.SYNERGIES, start_i + per_page - 1)
      local slot = 0
      for i = start_i, end_i do
        local s = meta_data.SYNERGIES[i]
        local rx, ry = mx + 36 + (slot % 2) * 290, my + 82 + math.floor(slot / 2) * 48
        love.graphics.setColor(P.ink); love.graphics.print(s.name, rx, ry)
        love.graphics.setColor(P.inkSoft); love.graphics.printf(s.tags, rx, ry + 15, 270, "left")
        slot = slot + 1
      end
      ui_w.button(ctx.ui, "syn_prev", mx + 24, my + mh - 44, 86, 28, "< Prev", { style = "parch", disabled = pg <= 1, onClick = function() ctx.synPage = pg - 1 end })
      love.graphics.setColor(P.ink); love.graphics.printf("Page " .. pg .. "/" .. max_page, mx + 114, my + mh - 36, 90, "center")
      ui_w.button(ctx.ui, "syn_next", mx + 208, my + mh - 44, 86, 28, "Next >", { style = "parch", disabled = pg >= max_page, onClick = function() ctx.synPage = pg + 1 end })
    else
      for i, a in ipairs(meta_data.ACHIEVEMENTS) do
        local rx, ry = mx + 36 + ((i - 1) % 2) * 290, my + 82 + math.floor((i - 1) / 2) * 48
        local own = has(ctx.meta.achievements, a.id)
        love.graphics.setColor(own and P.jade or P.inkSoft); love.graphics.print((own and "[★] " or "[ ] ") .. a.name, rx, ry)
        love.graphics.setColor(P.inkSoft); love.graphics.print(a.desc, rx, ry + 15)
      end
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Close", { style = "gold", onClick = function() ctx.modal = nil end })

  elseif m.type == "stats" then
    local saved = save.load_battle_reports()
    love.graphics.printf("BATTLE REPORTS  (" .. #saved .. " saved)", mx, my + 14, mw, "center")
    ui_w.button(ctx.ui, "rep_last", mx + 24, my + 38, 120, 24, "Last Fight", { active = ctx.reportsTab ~= "history", style = "parch", onClick = function() ctx.reportsTab = "last" end })
    ui_w.button(ctx.ui, "rep_hist", mx + 150, my + 38, 140, 24, "All Saved (" .. #saved .. ")", { active = ctx.reportsTab == "history", style = "parch", onClick = function() ctx.reportsTab = "history" end })
    ui_w.button(ctx.ui, "rep_clr", mx + mw - 120, my + 38, 96, 24, "Clear Log", { style = "crimson", onClick = function() save.clear_battle_reports(); notify("Reports cleared") end })
    if ctx.reportsTab == "history" then
      for i = 1, math.min(7, #saved) do
        local r = saved[i]
        local ry = my + 74 + (i - 1) * 34
        love.graphics.setColor(r.outcome == "win" and { 0.84, 0.96, 0.84, 1 } or { 0.98, 0.86, 0.86, 1 })
        love.graphics.rectangle("fill", mx + 24, ry, mw - 48, 28)
        love.graphics.setColor(P.ink)
        love.graphics.print(string.upper(r.outcome or "?") .. " · W" .. tostring(r.wave) .. " (" .. tostring(r.mode) .. ") · " .. tostring(r.duration) .. "s · DMG " .. tostring(r.totalDmg), mx + 34, ry + 7)
      end
      if #saved == 0 then love.graphics.setColor(P.inkSoft); love.graphics.printf("No saved reports yet.", mx, my + 140, mw, "center") end
    else
      local max_d = 1
      for _, r in ipairs(ctx.state.lastReport or {}) do if r.damage > max_d then max_d = r.damage end end
      for i, r in ipairs(ctx.state.lastReport or {}) do
        local ry = my + 74 + (i - 1) * 32
        love.graphics.setColor(P.ink); love.graphics.print(r.name, mx + 34, ry + 4)
        love.graphics.setColor(P.parchShade); love.graphics.rectangle("fill", mx + 180, ry + 4, 340, 16)
        love.graphics.setColor(P.crimson); love.graphics.rectangle("fill", mx + 180, ry + 4, 340 * (r.damage / max_d), 16)
        love.graphics.setColor(P.ink); love.graphics.print(tostring(r.damage), mx + 530, ry + 4)
      end
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Close", { style = "gold", onClick = function() ctx.modal = nil end })

  elseif m.type == "meta_tree" then
    love.graphics.printf("FORGE UPGRADES   |   Embers: " .. (ctx.meta.embers or 0), mx, my + 16, mw, "center")
    for i, u in ipairs(meta_data.META_UPGRADES) do
      local own = has(ctx.meta.unlocks, u.id)
      local bx = mx + 24 + ((i - 1) % 2) * 304
      local by = my + 56 + math.floor((i - 1) / 2) * 86
      ui_w.rect_bevel(bx, by, 288, 72, own and { 0.84, 0.94, 0.82, 1 } or { 0.96, 0.93, 0.82, 1 }, P.parchLight, P.parchShade, P.plumDark)
      love.graphics.setColor(P.ink); love.graphics.print(u.name, bx + 10, by + 8)
      love.graphics.setColor(P.inkSoft); love.graphics.printf(u.desc, bx + 10, by + 28, 178, "left")
      ui_w.button(ctx.ui, "mu_" .. u.id, bx + 196, by + 20, 82, 30, own and "OWNED" or (u.cost .. " Emb"), {
        style = own and "parch" or "gold", disabled = own or (ctx.meta.embers or 0) < u.cost,
        onClick = function()
          ctx.meta.embers = ctx.meta.embers - u.cost
          ctx.meta.unlocks[#ctx.meta.unlocks + 1] = u.id
          save.save_meta(ctx.meta); audio.play("evolve"); notify("Unlocked " .. u.name .. "!")
        end,
      })
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Done", { style = "gold", onClick = function() ctx.modal = nil end })

  elseif m.type == "settings" then
    local st = audio.get_state()
    local muted = audio.is_muted()
    love.graphics.printf("SETTINGS, PROFILE & AUDIO", mx, my + 14, mw, "center")
    love.graphics.setColor(P.ink)
    love.graphics.print("Player: " .. ((ctx.meta.profile and ctx.meta.profile.username) or "Forgemaster"), mx + 80, my + 40)
    ui_w.button(ctx.ui, "set_all", mx + 80, my + 62, 480, 32, muted and "TURN ALL AUDIO ON" or "TURN ALL AUDIO OFF (HARD MUTE)", { style = muted and "gold" or "crimson", onClick = function() audio.set_all_enabled(muted); ctx.meta.settings.sfxEnabled = audio.get_state().sfxEnabled; ctx.meta.settings.musicEnabled = audio.get_state().musicEnabled; save.save_meta(ctx.meta) end })
    ui_w.button(ctx.ui, "set_sfx", mx + 80, my + 102, 220, 34, "SFX: " .. (st.sfxEnabled and "ON" or "OFF"), { active = st.sfxEnabled, style = "parch", onClick = function() ctx.meta.settings.sfxEnabled = audio.toggle_sfx(); save.save_meta(ctx.meta) end })
    ui_w.button(ctx.ui, "set_mus", mx + 340, my + 102, 220, 34, "Music: " .. (st.musicEnabled and "ON" or "OFF"), { active = st.musicEnabled, style = "parch", onClick = function() ctx.meta.settings.musicEnabled = audio.toggle_music(); save.save_meta(ctx.meta) end })
    ui_w.button(ctx.ui, "set_vd", mx + 80, my + 144, 140, 30, "Vol -", { style = "parch", onClick = function() audio.set_master(st.masterVol - 0.1); ctx.meta.settings.masterVol = audio.get_state().masterVol; save.save_meta(ctx.meta); audio.play("click") end })
    love.graphics.setColor(P.ink); love.graphics.printf("Master: " .. math.floor(st.masterVol * 100 + 0.5) .. "%", mx + 220, my + 151, 200, "center")
    ui_w.button(ctx.ui, "set_vu", mx + 420, my + 144, 140, 30, "Vol +", { style = "parch", onClick = function() audio.set_master(st.masterVol + 0.1); ctx.meta.settings.masterVol = audio.get_state().masterVol; save.save_meta(ctx.meta); audio.play("click") end })
    ui_w.button(ctx.ui, "set_shk", mx + 80, my + 184, 220, 32, "Shake: " .. (ctx.meta.settings.shakeEnabled ~= false and "ON" or "OFF"), { style = "parch", onClick = function() ctx.meta.settings.shakeEnabled = not ctx.meta.settings.shakeEnabled; save.save_meta(ctx.meta) end })
    ui_w.button(ctx.ui, "set_pop", mx + 340, my + 184, 220, 32, "Popups: " .. (ctx.meta.settings.showPopups ~= false and "ON" or "OFF"), { style = "parch", onClick = function() ctx.meta.settings.showPopups = (ctx.meta.settings.showPopups == false); save.save_meta(ctx.meta) end })
    ui_w.button(ctx.ui, "set_tst", mx + 80, my + 224, 220, 32, "Test SFX Chime", { style = "gold", onClick = function() audio.play("jackpot"); notify("Played chime!") end })
    ui_w.button(ctx.ui, "set_fs",  mx + 340, my + 224, 220, 32, "Fullscreen", { style = "sky", onClick = function() local fs = love.window.getFullscreen(); love.window.setFullscreen(not fs) end })
    if ctx.confirmReset then
      ui_w.button(ctx.ui, "set_rst_y", mx + 80, my + 266, 220, 30, "CONFIRM CLEAR SLOT " .. ctx.menuSlot, { style = "crimson", onClick = function() save.clear_run(ctx.menuSlot); ctx.confirmReset = false; notify("Cleared Save Slot " .. ctx.menuSlot) end })
      ui_w.button(ctx.ui, "set_rst_n", mx + 340, my + 266, 220, 30, "Cancel", { style = "parch", onClick = function() ctx.confirmReset = false end })
    else
      ui_w.button(ctx.ui, "set_rst", mx + 80, my + 266, 220, 30, "Clear Save Slot " .. ctx.menuSlot, { style = "crimson", onClick = function() ctx.confirmReset = true end })
    end
    ui_w.button(ctx.ui, "set_rep", mx + 340, my + 266, 220, 30, "Battle Reports", { style = "sky", onClick = function() ctx.reportsTab = "history"; ctx.modal = { type = "stats" } end })
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Done", { style = "gold", onClick = function() ctx.confirmReset = false; ctx.modal = nil; ctx.paused = false end })

  elseif m.type == "pause" then
    love.graphics.printf("PAUSED", mx, my + 40, mw, "center")
    ui_w.button(ctx.ui, "p_res", mx + 210, my + 100, 220, 38, "RESUME", { style = "gold", onClick = function() ctx.modal = nil; ctx.paused = false end })
    ui_w.button(ctx.ui, "p_sav", mx + 210, my + 154, 220, 38, "SAVE & MENU", { style = "sky", onClick = function() save.save_run(ctx.state.saveSlot, ctx.state); ctx.modal = nil; ctx.paused = false; ctx.screen = "menu" end })
    ui_w.button(ctx.ui, "p_set", mx + 210, my + 208, 220, 38, "SETTINGS", { style = "parch", onClick = function() ctx.modal = { type = "settings" } end })
    ui_w.button(ctx.ui, "p_for", mx + 210, my + 262, 220, 38, "FORFEIT RUN", { style = "crimson", onClick = function() save.clear_run(ctx.state.saveSlot); ctx.state.result = "defeat"; ctx.state.resultReason = "Run forfeited."; ctx.modal = nil; ctx.paused = false; ctx.screen = "results" end })

  elseif m.type == "lab" then
    love.graphics.printf("BUILD LABORATORY", mx, my + 14, mw, "center")
    for i, uid in ipairs(content.UNIT_ORDER) do
      local bx = mx + 24 + ((i - 1) % 5) * 120
      local by = my + 48 + math.floor((i - 1) / 5) * 34
      ui_w.button(ctx.ui, "lu_" .. uid, bx, by, 112, 26, "+ " .. content.UNITS[uid].name, { style = "parch", onClick = function() run_mgr.summon_unit(ctx.state, ctx.meta, uid, "Lab", true) end })
    end
    local idx = 0
    for cid, c in pairs(items.CORES) do
      local bx = mx + 24 + (idx % 5) * 120
      local by = my + 132 + math.floor(idx / 5) * 34
      local on = has(ctx.state.cores, cid)
      ui_w.button(ctx.ui, "lc_" .. cid, bx, by, 112, 26, c.name:gsub(" Core", ""), { active = on, style = "parch", onClick = function()
        if on then for k, v in ipairs(ctx.state.cores) do if v == cid then table.remove(ctx.state.cores, k); break end end
        else ctx.state.cores[#ctx.state.cores + 1] = cid end
      end })
      idx = idx + 1
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Done", { style = "gold", onClick = function() ctx.modal = nil end })
  end
end

function M.draw(mx, my)
  ui_w.begin_frame(ctx.ui, mx, my)
  love.graphics.clear(P.bgOuter[1], P.bgOuter[2], P.bgOuter[3], 1)

  if ctx.screen == "splash" then
    love.graphics.setColor(P.plumDark); love.graphics.rectangle("fill", 0, 0, VW, VH)
    love.graphics.setColor(P.goldLight); love.graphics.printf("FATEFORGE", 0, 210, VW, "center")
    love.graphics.setColor(P.parch); love.graphics.printf("FORGE AN ARMY  ·  MANIPULATE FATE", 0, 250, VW, "center")
    ui_w.rect_bevel(VW / 2 - 140, 290, 280, 14, P.plumDark, P.parch, P.parch, P.parch)
    love.graphics.setColor(P.gold); love.graphics.rectangle("fill", VW / 2 - 138, 292, 276 * (1 - math.max(0, ctx.splashTimer)), 10)
    ui_w.hitbox(ctx.ui, "splash_skip", 0, 0, VW, VH, function() ctx.screen = "menu"; audio.apply_volume() end)
    return
  end

  if ctx.screen == "menu" or ctx.screen == "results" then
    battle_view.draw(ctx.bv, ctx.ui, 0, 0, VW, VH, { mode = "title", units = ctx.previewUnits, waveDef = director.get_wave_def(4, "campaign"), biomeId = ctx.screen == "results" and ctx.state.result == "victory" and "ancient_forest" or "frozen_kingdom" })
    love.graphics.setColor(P.goldLight); love.graphics.printf(ctx.screen == "results" and (ctx.state.result == "victory" and "VICTORY" or "DEFEAT") or "FATEFORGE", 0, 32, VW, "center")

    ui_w.parch_panel(VW / 2 - 220, 76, 440, 396, true)
    if ctx.screen == "results" then
      love.graphics.setColor(P.ink); love.graphics.printf(ctx.state.resultReason, VW / 2 - 200, 118, 400, "center")
      love.graphics.printf("Wave: " .. ctx.state.wave .. "   Spins: " .. ctx.state.stats.spins .. "   Matches: " .. ctx.state.stats.matches, VW / 2 - 200, 160, 400, "center")
      if ctx.state.result == "victory" and not ctx.state.endless then
        ui_w.button(ctx.ui, "res_end", VW / 2 - 120, 224, 240, 38, "ENDLESS MODE", { style = "crimson", onClick = function() ctx.state.endless = true; ctx.state.wave = 13; ctx.state.lives = math.max(1, ctx.state.lives); ctx.screen = "prep" end })
      end
      ui_w.button(ctx.ui, "res_ag", VW / 2 - 120, 276, 240, 38, "PLAY AGAIN", { style = "gold", onClick = start_new_run })
      ui_w.button(ctx.ui, "res_mn", VW / 2 - 120, 328, 240, 34, "MAIN MENU", { style = "parch", onClick = function() ctx.screen = "menu" end })
    else
      local modes = { { "campaign", "Campaign" }, { "boss_rush", "Boss Rush" }, { "daily", "Daily" }, { "lab", "Lab" } }
      for i, md in ipairs(modes) do
        ui_w.button(ctx.ui, "mm_" .. md[1], VW / 2 - 200 + (i - 1) * 102, 98, 96, 28, md[2], { active = ctx.menuMode == md[1], style = "parch", onClick = function() ctx.menuMode = md[1]; audio.play("click") end })
      end
      for i, cid in ipairs(content.COMMANDER_ORDER) do
        local bx = VW / 2 - 200 + ((i - 1) % 3) * 136
        local by = 136 + math.floor((i - 1) / 3) * 32
        ui_w.button(ctx.ui, "mc_" .. cid, bx, by, 128, 26, content.COMMANDERS[cid].name, { active = ctx.menuCmd == cid, style = "parch", onClick = function() ctx.menuCmd = cid; audio.play("click") end })
      end
      local acmd = content.COMMANDERS[ctx.menuCmd]
      love.graphics.setColor(P.inkSoft); love.graphics.printf(acmd.title .. "  |  " .. acmd.bonusDesc, VW / 2 - 200, 206, 400, "center")
      ui_w.button(ctx.ui, "btn_play", VW / 2 - 160, 236, 320, 42, "NEW RUN (SLOT " .. ctx.menuSlot .. ")", { style = "gold", onClick = start_new_run })

      -- 3 Save Slots row
      local slots = save.list_slots()
      for s = 1, 3 do
        local info = slots[s]
        local lbl = info.exists and ("S" .. s .. ": W" .. info.wave) or ("Slot " .. s .. " (Empty)")
        ui_w.button(ctx.ui, "sl_" .. s, VW / 2 - 200 + (s - 1) * 136, 290, 128, 28, lbl, { active = ctx.menuSlot == s, style = info.exists and "sky" or "parch", onClick = function()
          ctx.menuSlot = s
          if info.exists then load_saved_slot(s) end
        end })
      end
      ui_w.button(ctx.ui, "m_up", VW / 2 - 200, 334, 128, 30, "Upgrades", { style = "parch", onClick = function() ctx.modal = { type = "meta_tree" } end })
      ui_w.button(ctx.ui, "m_cx", VW / 2 - 64,  334, 128, 30, "Collection", { style = "parch", onClick = function() ctx.modal = { type = "codex" } end })
      ui_w.button(ctx.ui, "m_st", VW / 2 + 72,  334, 128, 30, "Settings", { style = "parch", onClick = function() ctx.modal = { type = "settings" } end })
      love.graphics.setColor(P.inkSoft); love.graphics.printf("Best W" .. ctx.meta.bestWave .. "  ·  Wins " .. ctx.meta.wins .. "  ·  Embers " .. (ctx.meta.embers or 0), VW / 2 - 200, 384, 400, "center")
      ui_w.button(ctx.ui, "m_exit", VW / 2 - 64, 412, 128, 28, "Exit", { style = "crimson", onClick = function() love.event.quit() end })
    end
    draw_modal()
    return
  end

  -- ACTIVE TABLETOP GAMEPLAY (Exact cozy pixel-art layout!)
  local st = ctx.state
  local cmd = content.COMMANDERS[st.commanderId] or content.COMMANDERS.warlord
  local wdef = run_mgr.current_wave_def(st)
  local locks = 0
  for i = 1, 9 do if st.slot.locks[i] then locks = locks + 1 end end
  local spin_cost = st.economy.spinCost + locks * cmd.lockCost

  -- Top HUD Strip
  local wave_cap = (st.mode == "boss_rush") and "/5" or (st.endless and "+" or "/12")
  ui_w.rect_bevel(8, 6, VW - 16, 30, P.plumMid, P.plumHi, P.plumDark, P.plumDark)
  love.graphics.setColor(P.goldLight)
  love.graphics.print("W" .. st.wave .. wave_cap .. "  HP:" .. st.lives .. "  Gold:" .. st.economy.gold .. "g  R:" .. st.economy.rerolls .. "  Ess:" .. (st.economy.essence or 0) .. "  Wild:" .. st.economy.wildTokens .. "  Units:" .. #st.units .. "/" .. st.armyCap .. (st.fateDebt > 0 and ("  Debt:" .. math.floor(st.fateDebt * 100) .. "%") or ""), 16, 14)
  ui_w.button(ctx.ui, "hud_spd", VW - 246, 10, 68, 22, ctx.speed .. "x Spd", { onClick = function() ctx.speed = (ctx.speed % 3) + 1 end })
  ui_w.button(ctx.ui, "hud_aud", VW - 170, 10, 72, 22, "Audio", { onClick = function() ctx.modal = { type = "settings" } end })
  ui_w.button(ctx.ui, "hud_pau", VW - 90,  10, 72, 22, "Pause", { onClick = function() ctx.paused = true; ctx.modal = { type = "pause" } end })

  -- LEFT: Hanging Slot Cabinet
  slot_view.draw(ctx.sv, ctx.ui, st.slot, 10, 48, 250, 224, tostring(spin_cost), ctx.wildMode, {
    onSpin = do_spin,
    onCell = handle_cell_click,
    onNudge = function(col) ctx.nudgeMode = true; handle_cell_click(col) end,
  })
  ui_w.button(ctx.ui, "btn_spin", 10, 278, 128, 34, "SPIN " .. spin_cost .. "g", { style = "gold", disabled = ctx.screen ~= "prep" or ctx.sv.spinning or st.economy.gold < spin_cost, onClick = do_spin })
  ui_w.button(ctx.ui, "btn_fgt", 144, 278, 108, 34, "FIGHT", { style = "crimson", disabled = ctx.screen ~= "prep" or ctx.sv.spinning, onClick = start_combat })

  -- Fortune bar
  local fpct = math.min(1, st.slot.fortuneCharge / slot_engine.FORTUNE_THRESHOLD)
  ui_w.rect_bevel(10, 318, 242, 16, P.plumDark, P.plumHi, P.plumDark, P.plumDark)
  love.graphics.setColor(fpct >= 1 and P.gold or P.sky); love.graphics.rectangle("fill", 12, 320, 238 * fpct, 12)
  love.graphics.setColor(P.textLight); love.graphics.printf(fpct >= 1 and "FORTUNE READY" or ("Fortune " .. math.floor(fpct * 100) .. "%"), 10, 319, 242, "center")

  -- 3x2 Utility Tools
  ui_w.button(ctx.ui, "u_nd", 10, 340, 78, 24, "Nudge " .. (st.economy.nudges or 0), { active = ctx.nudgeMode, disabled = ctx.screen ~= "prep" or (st.economy.nudges or 0) <= 0, onClick = function() ctx.nudgeMode = not ctx.nudgeMode; ctx.rotateMode = false; ctx.wildMode = false end })
  ui_w.button(ctx.ui, "u_rt", 92, 340, 78, 24, "Rot " .. (st.economy.rotates or 0), { active = ctx.rotateMode, disabled = ctx.screen ~= "prep" or (st.economy.rotates or 0) <= 0, onClick = function() ctx.rotateMode = not ctx.rotateMode; ctx.nudgeMode = false; ctx.wildMode = false end })
  ui_w.button(ctx.ui, "u_oc", 174, 340, 78, 24, "Boost", { active = st.slot.overclockActive, disabled = ctx.screen ~= "prep", onClick = function() st.slot.overclockActive = not st.slot.overclockActive; st.economy.overclockDebt = st.slot.overclockActive and math.min(0.45, st.economy.overclockDebt + 0.18) or math.max(0, st.economy.overclockDebt - 0.18) end })
  ui_w.button(ctx.ui, "u_wl", 10, 368, 78, 24, "Wild " .. st.economy.wildTokens, { active = ctx.wildMode, disabled = ctx.screen ~= "prep" or st.economy.wildTokens <= 0, onClick = function() ctx.wildMode = not ctx.wildMode; ctx.absorbMode = false end })
  ui_w.button(ctx.ui, "u_db", 92, 368, 78, 24, "Debt", { onClick = function() ctx.modal = { type = "debt" } end })
  ui_w.button(ctx.ui, "u_ds", 174, 368, 78, 24, "Destiny", { active = st.destinyMod ~= nil, onClick = function() ctx.modal = { type = "destiny" } end })

  -- Col Reroll row
  for c = 1, 3 do
    ui_w.button(ctx.ui, "rr_" .. c, 10 + (c - 1) * 82, 396, 78, 22, "C" .. c .. (st.economy.rerolls > 0 and " 1R" or (" " .. st.economy.colRerollCost .. "g")), { disabled = ctx.screen ~= "prep" or ctx.sv.spinning, onClick = function()
      local res = run_mgr.reroll_column(st, ctx.meta, c)
      if res.ok then audio.play("spin") else notify(res.reason) end
    end })
  end

  -- Recessed Core / Relic / Equipment Square Tray
  ui_w.rect_bevel(10, 424, 242, 104, { 0.14, 0.11, 0.14, 1 }, P.plumDark, P.plumDark, P.plumDark)
  local tray = {}
  for _, cid in ipairs(st.cores) do tray[#tray + 1] = { id = cid, label = items.CORES[cid].name, tip = items.CORES[cid].desc, col = P.sky } end
  for _, rid in ipairs(st.relics) do tray[#tray + 1] = { id = rid, label = items.RELICS[rid].name, tip = items.RELICS[rid].desc, col = P.gold } end
  for _, eid in ipairs(st.inventoryEquipment) do tray[#tray + 1] = { id = eid, label = items.EQUIPMENT[eid].name, tip = items.EQUIPMENT[eid].desc, col = P.violet, eqId = eid } end
  for i = 1, math.min(10, #tray) do
    local tx = 16 + ((i - 1) % 5) * 46
    local ty = 432 + math.floor((i - 1) / 5) * 46
    local it = tray[i]
    ui_w.rect_bevel(tx, ty, 40, 40, { 0.22, 0.18, 0.24, 1 }, it.col, P.plumDark, P.plumDark)
    love.graphics.setColor(1, 1, 1); love.graphics.draw(sprites.get(it.id), tx + 6, ty + 6, 0, 2.2, 2.2)
    ui_w.hitbox(ctx.ui, "tr_" .. i, tx, ty, 40, 40, function()
      if it.eqId and ctx.selectedUid then
        for _, u in ipairs(st.units) do
          if u.uid == ctx.selectedUid then
            local prev_eq = u.equipmentId
            u.equipmentId = it.eqId
            for k, v in ipairs(st.inventoryEquipment) do if v == it.eqId then table.remove(st.inventoryEquipment, k); break end end
            if prev_eq then st.inventoryEquipment[#st.inventoryEquipment + 1] = prev_eq end
            notify("Equipped " .. it.label); audio.play("click"); break
          end
        end
      else
        notify(it.label .. ": " .. it.tip, 2.6)
      end
    end)
  end

  -- RIGHT: Cream-Parchment Framed Battlefield + Side Bookmark Tabs
  local bx, by, bw, bh = 272, 46, 622, 294
  ui_w.parch_panel(bx, by, bw, bh, true)
  local sel_u = nil
  for _, u in ipairs(st.units) do if u.uid == ctx.selectedUid then sel_u = u end end
  battle_view.draw(ctx.bv, ctx.ui, bx + 8, by + 8, bw - 16, bh - 16, {
    mode = ctx.screen == "combat" and "combat" or "prep",
    biomeId = wdef.biome,
    units = st.units,
    waveDef = wdef,
    combatSim = ctx.combatSim,
    selectedUnit = sel_u,
    absorbMode = ctx.absorbMode,
    computeStats = function(u) return units_mod.compute_effective_stats(u, st.relics) end,
    onCell = handle_board_click,
    onFocus = function(uid) if ctx.combatSim then ctx.combatSim.focusEnemyUid = uid; st.order = "focus"; ctx.combatSim.order = "focus"; notify("Focusing target!") end end,
  })
  -- Top wave timeline & biome badge + top-right Play button inside arena!
  local bname = content.BIOMES[wdef.biome] and content.BIOMES[wdef.biome].name or wdef.biome
  ui_w.rect_bevel(bx + 20, by + 14, 150, 22, P.plumMid, P.plumHi, P.plumDark, P.plumDark)
  love.graphics.setColor(P.parchLight); love.graphics.printf(bname, bx + 20, by + 18, 150, "center")
  ui_w.rect_bevel(bx + bw / 2 - 64, by + 14, 128, 22, P.plumMid, P.plumHi, P.plumDark, P.plumDark)
  love.graphics.setColor(P.goldLight); love.graphics.printf(wdef.name:sub(1, 18), bx + bw / 2 - 64, by + 18, 128, "center")
  if ctx.screen == "prep" then
    ui_w.button(ctx.ui, "ov_play", bx + bw - 56, by + 14, 42, 28, "▶", { style = "gold", onClick = start_combat })
  end

  -- Cancel Banner inside Arena
  if ctx.absorbMode or ctx.wildMode or ctx.nudgeMode or ctx.rotateMode then
    local txt = ctx.absorbMode and "Tap another unit to absorb" or ctx.wildMode and "Tap a reel cell -> Wild" or ctx.nudgeMode and "Tap column to Nudge" or "Tap cell to rotate 2x2"
    ui_w.parch_panel(bx + 150, by + bh - 44, 320, 30, false)
    love.graphics.setColor(P.ink); love.graphics.print(txt, bx + 162, by + bh - 36)
    ui_w.button(ctx.ui, "cn_mode", bx + 402, by + bh - 41, 60, 24, "Cancel", { style = "crimson", onClick = function() ctx.absorbMode = false; ctx.wildMode = false; ctx.nudgeMode = false; ctx.rotateMode = false end })
  end

  -- Right Bookmark Tabs
  local tabs = {
    { "Stats", function() ctx.modal = { type = "stats" } end, "parch" },
    { "Book",  function() ctx.modal = { type = "codex" } end, "plum" },
    { "Shop",  function()
      if ctx.screen ~= "prep" then notify("Shop open between waves."); return end
      if not st.shopState then
        local rsvc = rng_mod.RngService.restore(st.rngSnap)
        st.shopState = rewards.generate_shop_offers(st, rsvc:stream("rewards"), { extraSlot = has(ctx.meta.unlocks, "shop_slot"), discountMult = has(ctx.meta.unlocks, "shop_discount") and 0.85 or 1.0 })
        st.rngSnap = rsvc:snapshot()
      end
      ctx.modal = { type = "shop" }
    end, "parch" },
    { "Odds", function() ctx.modal = { type = "odds" } end, "plum", hidden = ctx.meta.settings.showOdds == false },
    { "Debt", function() ctx.modal = { type = "debt" } end, "parch" },
  }
  if st.mode == "lab" then tabs[#tabs + 1] = { "Lab", function() ctx.modal = { type = "lab" } end, "sky" } end
  local tab_i = 0
  for i, tb in ipairs(tabs) do
    if not tb.hidden then
      tab_i = tab_i + 1
      ui_w.button(ctx.ui, "tb_" .. i, bx + bw + 4, by + 16 + (tab_i - 1) * 44, 52, 36, tb[1], { style = tb[3], onClick = tb[2] })
    end
  end

  -- Chunky Army Tile Bar hugging parchment frame!
  local max_slots = math.min(9, math.max(#st.units, st.armyCap))
  for i = 1, max_slots do
    local tx, ty = 272 + (i - 1) * 56, 348
    local u = st.units[i]
    if u then
      local bg = (u.uid == ctx.selectedUid) and { 0.44, 0.33, 0.14, 1 } or u.evolutionId and { 0.31, 0.23, 0.12, 1 } or u.advanced and { 0.14, 0.28, 0.38, 1 } or P.plumMid
      local bd = (u.uid == ctx.selectedUid) and P.gold or u.advanced and P.sky or P.plumDark
      ui_w.rect_bevel(tx, ty, 50, 48, bg, bd, P.plumDark, P.plumDark)
      love.graphics.setColor(1, 1, 1); love.graphics.draw(sprites.get(u.evolutionId or u.baseId), tx + 9, ty + 7, 0, 2.7, 2.7)
      if u.stars > 1 then love.graphics.setColor(P.gold); love.graphics.print(string.rep("*", u.stars), tx + 3, ty + 1) end
      if u.locked then love.graphics.setColor(P.sky); love.graphics.print("L", tx + 38, ty + 32) end
      ui_w.hitbox(ctx.ui, "at_" .. u.uid, tx, ty, 50, 48, function() ctx.selectedUid = u.uid; audio.play("click") end)
    else
      ui_w.rect_bevel(tx, ty, 50, 48, { 0.14, 0.11, 0.14, 1 }, P.plumDark, P.plumDark, P.plumDark)
    end
  end

  -- Tactical Orders Bar + Emote + Squad Switcher
  local orders = { { "balanced", "Bal" }, { "aggressive", "Agg" }, { "hold", "Hold" }, { "protect", "Def" }, { "focus", "Foc" }, { "retreat", "Ret" } }
  for i, ord in ipairs(orders) do
    ui_w.button(ctx.ui, "ord_" .. ord[1], 272 + (i - 1) * 56, 404, 52, 24, ord[2], { active = st.order == ord[1], onClick = function() st.order = ord[1]; if ctx.combatSim then ctx.combatSim.order = ord[1] end end })
  end
  ui_w.button(ctx.ui, "btn_emote", 614, 404, 64, 24, "Emote", { active = ctx.emoteOpen, style = "parch", onClick = function() ctx.emoteOpen = not ctx.emoteOpen; audio.play("click") end })
  if #st.units >= 2 and ctx.screen == "prep" then
    love.graphics.setColor(P.goldLight); love.graphics.print("Fight:", 686, 409)
    for n = 1, math.min(4, #st.units - 1) do
      ui_w.button(ctx.ui, "dl_" .. n, 728 + (n - 1) * 28, 404, 24, 24, tostring(n), { active = st.deployLimit == n, onClick = function() set_deploy_limit(n) end })
    end
    ui_w.button(ctx.ui, "dl_all", 844, 404, 42, 24, "ALL", { active = st.deployLimit == nil, onClick = function() set_deploy_limit(nil) end })
  elseif #st.units >= 2 and ctx.screen == "combat" and ctx.combatSim then
    local bx_t = 686
    for _, u in ipairs(st.units) do
      local alive_in = false
      for _, a in ipairs(ctx.combatSim.allies) do if a.alive and a.uid == u.uid then alive_in = true end end
      if not alive_in and bx_t < 890 then
        local target_u = u
        ui_w.button(ctx.ui, "tg_" .. u.uid, bx_t, 404, 56, 24, "IN:" .. u.name:sub(1, 3), { style = "sky", onClick = function() tag_in_reserve(target_u, "swap") end })
        bx_t = bx_t + 60
      end
    end
  end
  if ctx.screen == "combat" and ctx.combatSim then
    love.graphics.setColor(P.goldLight); love.graphics.print(string.format("%.1fs", ctx.combatSim.time), 900, 409)
  end
  if ctx.emoteOpen then
    for i, em in ipairs(emotes_data.EMOTES) do
      local ex = 272 + (i - 1) * 66
      ui_w.button(ctx.ui, "em_" .. em.id, ex, 372, 62, 26, em.label, { style = "parch", onClick = function()
        local anchor = sel_u or st.units[1]
        if anchor then battle_view.add_emote(ctx.bv, anchor.col or 1, anchor.row or 1, em, anchor.uid) end
        audio.play_emote(em.id)
        ctx.emoteOpen = false
      end })
    end
  end

  -- Bottom Unit Inspector Card
  ui_w.rect_bevel(272, 434, 678, 94, P.plumMid, P.plumHi, P.plumDark, P.plumDark)
  if sel_u then
    local eff = units_mod.compute_effective_stats(sel_u, st.relics, { gold = st.economy.gold })
    local ab = units_mod.get_unit_ability(sel_u)
    ui_w.rect_bevel(282, 444, 52, 52, P.parch, P.parchLight, P.parchShade, P.plumDark)
    love.graphics.setColor(1, 1, 1); love.graphics.draw(sprites.get(sel_u.evolutionId or sel_u.baseId), 288, 450, 0, 3.2, 3.2)
    love.graphics.setColor(units_mod.get_unit_color(sel_u))
    love.graphics.print(sel_u.name .. (sel_u.advanced and " [ADV]" or "") .. " " .. string.rep("★", sel_u.stars), 344, 446)
    love.graphics.setColor(P.textDim)
    love.graphics.print(ab.name .. ": " .. ab.desc, 344, 464)
    love.graphics.setColor(P.goldLight)
    love.graphics.print("HP " .. eff.maxHp .. "  ATK " .. eff.attack .. "  MAG " .. eff.magicPower .. "  ARM " .. eff.armor .. "  SPD " .. string.format("%.2f", eff.attackSpeed) .. "  CRIT " .. math.floor(eff.critChance * 100) .. "%", 344, 484)
    if sel_u.trait or sel_u.element then
      love.graphics.setColor(P.sky)
      love.graphics.print("Trait: " .. (sel_u.trait or "none") .. "   Elem: " .. (sel_u.element or "none") .. "   Log: " .. (st.logs[1] or ""), 284, 506)
    else
      love.graphics.setColor(P.textDim); love.graphics.print(st.logs[1] or "", 284, 506)
    end
    ui_w.button(ctx.ui, "in_lk", 734, 446, 66, 26, sel_u.locked and "Unlock" or "Lock", { active = sel_u.locked, onClick = function() sel_u.locked = not sel_u.locked; audio.play("click") end })
    ui_w.button(ctx.ui, "in_ab", 806, 446, 68, 26, ctx.absorbMode and "Cancel" or "Absorb", { active = ctx.absorbMode, disabled = ctx.screen ~= "prep" or #st.units < 2, onClick = function() ctx.absorbMode = not ctx.absorbMode; ctx.wildMode = false end })
    if sel_u.readyToEvolve and not sel_u.evolutionId then
      ui_w.button(ctx.ui, "in_ev", 880, 446, 60, 26, "Evolve", { style = "gold", onClick = function() ctx.modal = { type = "evolve", unit = sel_u } end })
    end
  end

  draw_modal()

  -- Toast notification
  if ctx.toast then
    ui_w.parch_panel(VW / 2 - 200, 12, 400, 28, false)
    love.graphics.setColor(P.ink); love.graphics.printf(ctx.toast, VW / 2 - 194, 19, 388, "center")
  end
end

function M.mousepressed(mx, my, button)
  if button ~= 1 then return end
  if ctx.screen == "prep" and not ctx.modal and ctx.sv and ctx.sv.leverRect then
    local lr = ctx.sv.leverRect
    if mx >= lr.x and mx <= lr.x + lr.w and my >= lr.y and my <= lr.y + lr.h then
      ctx.leverDragging = true
      ctx.leverStartY = my
      slot_view.set_lever_pull(ctx.sv, 0.35, true)
      return
    end
  end
  ui_w.click(ctx.ui, mx, my)
end

function M.mousemoved(mx, my)
  if ctx.leverDragging and ctx.sv then
    local delta = math.max(0, my - ctx.leverStartY)
    slot_view.set_lever_pull(ctx.sv, math.min(1, 0.35 + delta / 75), true)
  end
end

function M.mousereleased()
  if ctx.leverDragging and ctx.sv then
    ctx.leverDragging = false
    slot_view.set_lever_pull(ctx.sv, 0, false)
    do_spin()
  end
end

function M.keypressed(key)
  if ctx.screen == "splash" then ctx.screen = "menu"; return end
  if key == "escape" then
    if ctx.modal then ctx.modal = nil; ctx.paused = false
    else ctx.absorbMode, ctx.wildMode, ctx.nudgeMode, ctx.rotateMode = false, false, false, false end
  elseif ctx.screen == "prep" then
    if key == "space" then do_spin()
    elseif key == "return" then start_combat()
    elseif key == "1" or key == "2" or key == "3" then run_mgr.reroll_column(ctx.state, ctx.meta, tonumber(key))
    elseif key == "p" then ctx.paused = true; ctx.modal = { type = "pause" }
    elseif key == "c" then ctx.modal = { type = "codex" }
    elseif key == "s" then
      if not ctx.state.shopState then
        local rsvc = rng_mod.RngService.restore(ctx.state.rngSnap)
        ctx.state.shopState = rewards.generate_shop_offers(ctx.state, rsvc:stream("rewards"))
        ctx.state.rngSnap = rsvc:snapshot()
      end
      ctx.modal = { type = "shop" }
    end
  elseif ctx.screen == "combat" and key == "p" then
    ctx.paused = not ctx.paused
    ctx.modal = ctx.paused and { type = "pause" } or nil
  end
end

function M.wheelmoved(y)
  if ctx.modal and ctx.modal.type == "codex" and ctx.codexTab == "synergies" then
    local max_page = math.max(1, math.ceil(#meta_data.SYNERGIES / 10))
    if y < 0 and (ctx.synPage or 1) < max_page then ctx.synPage = (ctx.synPage or 1) + 1
    elseif y > 0 and (ctx.synPage or 1) > 1 then ctx.synPage = (ctx.synPage or 1) - 1 end
  end
end

return M
