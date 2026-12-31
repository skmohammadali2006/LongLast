-- REAL LÖVE2D 11.5 Live Gameplay Recorder for LongLast Launch Trailer
-- Drives the ACTUAL unmodified src/screens/app.lua game at exact 1280x720, 30 fps!
-- Captures every real rendered frame straight from LÖVE2D via captureScreenshot.
local app = require("src.screens.app")

local VW, VH = 960, 540
local scale, offset_x, offset_y = 1, 0, 0
local full_x, full_y, full_w, full_h = 0, 0, VW, VH

local FPS = 30
local DT = 1 / FPS
local TOTAL_FRAMES = 83 * FPS -- 83.00s real gameplay (opener + end card added in ffmpeg -> 90.00s!)
local frame_idx = 0
local waiting_shot = false
local out_dir = os.getenv("CAPTURE_DIR") or "frames"

-- Find internal upvalues cleanly without modifying love2d/
local function get_uv(fn, target)
  if not fn then return nil end
  for i = 1, 60 do
    local n, v = debug.getupvalue(fn, i)
    if not n then break end
    if n == target then return v end
  end
  return nil
end

local ctx, start_new_run, do_spin, start_combat, units_mod, arena_maps, content, director, combat_mod

local function recalc_viewport()
  local ww, wh = love.graphics.getDimensions()
  ww, wh = math.max(1, ww), math.max(1, wh)
  scale = math.max(0.001, math.min(ww / VW, wh / VH))
  offset_x = math.floor((ww - VW * scale) / 2)
  offset_y = math.floor((wh - VH * scale) / 2)
  full_x = -offset_x / scale
  full_y = -offset_y / scale
  full_w = ww / scale
  full_h = wh / scale
end

-- Build a strong exciting squad for live combat showcase
local function equip_showcase_squad(biome_id, wave_num, is_boss, endless)
  if not ctx.state then start_new_run() end
  local st = ctx.state
  st.preferredBiome = biome_id or "ancient_forest"
  st.arenaMap = arena_maps.create_progress(st.preferredBiome)
  st.wave = wave_num or 4
  st.endless = endless or false
  st.lives = 6
  st.economy.gold = 370 + (endless and 2080 or 0)
  st.economy.gems = 8
  st.economy.coins = 12
  st.economy.wildTokens = 3
  st.economy.nudges = 2
  st.economy.rotates = 2
  st.economy.bandages = 3
  st.armyCap = 6
  st.deployLimit = 6
  st.units = {}
  local squad = {
    { id = "vanguard",   r = 1, c = 2, adv = true },
    { id = "ironclad",   r = 2, c = 2, adv = true },
    { id = "knight",     r = 0, c = 2, adv = true },
    { id = "arcanist",   r = 1, c = 0, adv = true },
    { id = "skirmisher", r = 0, c = 0, adv = true },
    { id = "sunweaver",  r = 2, c = 0, adv = true },
  }
  for _, s in ipairs(squad) do
    local u = units_mod.create_unit(s.id, s.r, s.c, { advanced = s.adv })
    u.benched = false
    u.level = is_boss and 3 or 2
    st.units[#st.units + 1] = u
  end
  st.slot.grid = { "vanguard", "ironclad", "skirmisher", "arcanist", "arcanist", "arcanist", "wild", "coin", "sunweaver" }
  st.slot.fortuneCharge = 80
  ctx.modal = nil
  ctx.speed = 1
  if is_boss then
    st.wave = (wave_num == 98) and 98 or 12
  end
  ctx.screen = "prep"
end

-- Helper to trigger a real scripted moment once per timestamp
local did = {}
local function once(key, fn)
  if did[key] then return end
  did[key] = true
  local ok, err = pcall(fn)
  if not ok then io.stderr:write("TRAILER_STEP_ERR [" .. key .. "]: " .. tostring(err) .. "\n") end
end

local function script_step(t)
  -- 0.0..3.5s: Real Homepage (cover art + animated characters + sculpted Ember pill!)
  if t < 3.5 then
    once("home", function()
      ctx.screen = "menu"
      ctx.modal = nil
      ctx.meta.embers = 520
      ctx.meta.unlocks = { "eco_start", "eco_interest", "cbt_atk", "cbt_hp", "tac_reroll" }
      ctx.meta.discoveredUnits = content.UNIT_ORDER
      ctx.meta.discoveredBosses = { "gatebreaker", "reel_eater", "ash_colossus", "mirror_queen", "time_warden" }
      if ctx.account then
        ctx.account.embers = 520
        ctx.account.bankedGems = 12
        ctx.account.bankedCoins = 18
        ctx.account.level = 5
      end
    end)

  -- 3.5..11.5s: Real Sunlit Glade Tabletop + Real Slot Spins!
  elseif t < 11.5 then
    once("prep_meadow", function() equip_showcase_squad("ancient_forest", 4, false, false) end)
    if t >= 4.4 then once("spin1", function() if do_spin then do_spin() end end) end
    if t >= 7.6 then once("spin2", function() if do_spin then do_spin() end end) end
    if t >= 10.6 then once("fgt1", function() if start_combat then start_combat() end end) end

  -- 11.5..23.0s: Real Live Combat (Sunlit Glade — swords, arrows, fire!)
  elseif t < 23.0 then
    if ctx.screen ~= "combat" then
      once("fgt1_retry", function() equip_showcase_squad("ancient_forest", 5, false, false); start_combat() end)
    end

  -- 23.0..27.5s: Real Collection Book ("codex")!
  elseif t < 27.5 then
    once("codex_u", function()
      ctx.screen = "prep"
      ctx.codexTab = "units"
      ctx.codexSel = "vanguard"
      ctx.modal = { type = "codex" }
    end)
    if t >= 25.3 then once("codex_b", function() ctx.codexTab = "bosses"; ctx.codexSel = "gatebreaker" end) end

  -- 27.5..32.0s: Real 12-Node Skill Tree!
  elseif t < 32.0 then
    once("tree", function() ctx.modal = { type = "meta_tree" } end)

  -- 32.0..36.5s: Real Store (Forged Swords -> Heroes -> Packs)!
  elseif t < 36.5 then
    once("store_sw", function() ctx.storeTab = "sword"; ctx.modal = { type = "store" } end)
    if t >= 33.8 then once("store_ch", function() ctx.storeTab = "character" end) end
    if t >= 35.3 then once("store_pk", function() ctx.storeTab = "pack" end) end

  -- 36.5..41.0s: Real 10-Node Branching World Map!
  elseif t < 41.0 then
    once("wmap", function()
      if ctx.state and not ctx.state.arenaMap then ctx.state.arenaMap = arena_maps.create_progress("ancient_forest") end
      ctx.modal = { type = "world_map" }
    end)

  -- 41.0..45.0s: Real Vault / Treasury (Gems, Coins, Health Bandages)!
  elseif t < 45.0 then
    once("vault", function() ctx.modal = { type = "treasury" } end)

  -- 45.0..75.0s: Real Multi-Arena & Boss Wave Combat Showcase across ALL 7 other arenas!
  elseif t < 49.5 then
    once("a_cavern", function() equip_showcase_squad("void_realm", 12, true, false); start_combat() end)
  elseif t < 54.0 then
    once("a_canyon", function() equip_showcase_squad("volcanic_lands", 12, true, false); start_combat() end)
  elseif t < 58.5 then
    once("a_winter", function() equip_showcase_squad("frozen_kingdom", 12, true, false); start_combat() end)
  elseif t < 62.5 then
    once("a_sky", function() equip_showcase_squad("sky_citadel", 8, false, false); start_combat() end)
  elseif t < 66.5 then
    once("a_sunken", function() equip_showcase_squad("sunken_sanctum", 9, false, false); start_combat() end)
  elseif t < 71.0 then
    once("a_obsidian", function() equip_showcase_squad("obsidian_caldera", 12, true, false); start_combat() end)
  elseif t < 75.0 then
    once("a_starlight", function() equip_showcase_squad("starlight_nexus", 12, true, false); start_combat() end)

  -- 75.0..83.0s: Real Endless Mode Wave 98!
  else
    once("a_endless", function() equip_showcase_squad("starlight_nexus", 98, true, true); start_combat() end)
  end
end

function love.load()
  love.graphics.setDefaultFilter("linear", "linear")
  local font = love.graphics.newFont(12)
  love.graphics.setFont(font)
  if love.window and love.window.setMode then
    love.window.setMode(1280, 720, { fullscreen = false, vsync = 0, resizable = false })
  end
  recalc_viewport()
  app.init()

  -- Grab upvalues from real app.lua
  ctx           = get_uv(app.init, "ctx")
  units_mod     = get_uv(app.init, "units_mod")
  start_new_run = get_uv(app.draw, "start_new_run")
  do_spin       = get_uv(app.draw, "do_spin")
  start_combat  = get_uv(app.draw, "start_combat")
  arena_maps    = get_uv(app.draw, "arena_maps")
  content       = get_uv(app.draw, "content")
  director      = get_uv(app.draw, "director")
  combat_mod    = get_uv(app.draw, "combat_mod")

  -- Preload ALL HD assets synchronously so zero blank/loading frames appear!
  local hd = get_uv(app.init, "hd")
  if hd and hd.load_next_step then
    for _ = 1, 200 do
      if hd.load_next_step() then break end
    end
  end
  -- Bypass splash & auth gate cleanly
  ctx.screen = "menu"
  ctx.splashTimer = 0
  ctx.modal = nil
  os.execute("mkdir -p " .. out_dir)
  io.stderr:write("TRAILER_REC_STARTED frames=" .. TOTAL_FRAMES .. "\n")
end

-- Override love.run for deterministic exact 30fps fixed-step capture!
function love.run()
  love.load()
  while frame_idx < TOTAL_FRAMES do
    if love.event then
      love.event.pump()
      for name, a, b, c, d, e, f in love.event.poll() do
        if name == "quit" then return 0 end
      end
    end

    local t = frame_idx * DT
    script_step(t)
    app.update(DT)

    love.graphics.origin()
    love.graphics.clear(0.08, 0.11, 0.18, 1)
    love.graphics.push()
    love.graphics.translate(offset_x, offset_y)
    love.graphics.scale(scale, scale)
    app.draw(480, 270, full_x, full_y, full_w, full_h)
    love.graphics.pop()

    -- Save exact frame as PNG (via raw FileData -> disk directly, zero async race!)
    local path = string.format("%s/f_%05d.png", out_dir, frame_idx)
    local done_cap = false
    love.graphics.captureScreenshot(function(imgdata)
      local fd = imgdata:encode("png")
      local fh = io.open(path, "wb")
      if fh then fh:write(fd:getString()); fh:close() end
      done_cap = true
    end)
    love.graphics.present()
    -- Flush screenshot callback synchronously before next frame
    local spins = 0
    while not done_cap and spins < 100 do
      if love.event then love.event.pump() end
      spins = spins + 1
    end

    frame_idx = frame_idx + 1
    if frame_idx % 300 == 0 then
      io.stderr:write(string.format("CAPTURED %d/%d (%.1fs)\n", frame_idx, TOTAL_FRAMES, t))
    end
  end
  io.stderr:write("TRAILER_REC_DONE\n")
  return 0
end
