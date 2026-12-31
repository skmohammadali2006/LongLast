-- LongLast LÖVE2D Complete Screen Router & Immediate-Mode Tabletop UI
local P = require("src.gfx.palette")
local ui_w = require("src.gfx.ui_widgets")
local sprites = require("src.gfx.sprites")
local slot_view = require("src.gfx.slot_view")
local battle_view = require("src.gfx.battle_view")
local hd = require("src.gfx.hd_assets")
local audio = require("src.audio.audio_manager")

local content = require("src.data.content")
local items = require("src.data.items")
local emotes_data = require("src.data.emotes")
local meta_data = require("src.data.meta")
local store_cat = require("src.data.store_catalog")
local arena_maps = require("src.data.arena_maps")
local legal_data = require("src.data.legal")
local accounts = require("src.core.accounts")
local custom_heroes = require("src.core.custom_heroes")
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
local updater = require("src.core.updater")
local posthog = require("src.core.posthog_analytics")
local supabase = require("src.core.supabase_sync")
local game_balance = require("src.core.game_balance")
local sb_cfg = require("src.core.supabase_config")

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
  menuStartStage = 1,
  menuBiome = "ancient_forest",
  menuSlot = 1,
  account = nil,
  accTab = "profile",
  authTab = "signin",
  storeTab = "character",
  legalTab = "about",
  reportFilter = "all",
  expandedReportId = nil,
  mpState = nil,
  selMapNodeId = nil,
  textFocus = nil, -- { key = "rename"|"bio"|"heroName"|"authUser"|"authPass"|"pwCur"|"pwNew"|"armyCode"|"bugText"|"cloudEmail"|"cloudPass"|"cloudUser"|"delDetails"|"delConfirm" }
  inputs = { rename = "", bio = "", authUser = "", authPass = "", pwCur = "", pwNew = "", armyCode = "", heroName = "Dawn Warden", bugText = "", cloudEmail = "", cloudPass = "", cloudUser = "", delDetails = "", delConfirm = "" },
  cloudMsg = nil,
  cloudMsgOk = false,
  cloudGateTab = "signin",
  delReason = "privacy",
  delMsg = nil,
  delMsgOk = false,
  delSubmitted = false,
  showPass = false,
  floatKb = false,
  kbShift = false,
  kbX = 210,
  kbY = 308,
  kbDragging = false,
  kbDragDX = 0,
  kbDragDY = 0,
  heroDraft = { id = nil, baseId = "vanguard", element = "fire", trait = "loyal", primaryIdx = 1, secondaryIdx = 2, crest = "*", stats = { hp = 3, atk = 3, arm = 2, spd = 2 } },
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

local build_cloud_snapshot, apply_cloud_snapshot, sync_cloud_now

function M.init()
  local check = registry.validate()
  if not check.ok then
    print("Content registry warnings:")
    for _, e in ipairs(check.errors) do print("  - " .. e) end
  end
  if type(os) == "table" and os.time then math.randomseed(os.time()) end
  ctx.meta = save.load_meta()
  ctx.account = accounts.get_active()
  local init_emb = math.max(0, math.floor(tonumber(ctx.meta.embers) or 0), math.floor(tonumber(ctx.account.embers) or 0))
  ctx.meta.embers = init_emb
  ctx.account.embers = init_emb
  ctx.meta.equippedSword = store_cat.get_sword(ctx.account.equippedSword)
  P.apply_theme(store_cat.get_theme(ctx.account.equippedTheme))
  ctx.inputs.rename = ctx.account.username or "Guest"
  ctx.inputs.bio = ctx.account.bio or "Forge Challenger"
  -- Fast splash boot: ONLY cover art + fonts load immediately (ZERO black screen!)
  hd.init_fast()
  audio.init(ctx.meta.settings)
  posthog.init()
  supabase.init()
  supabase.get_public_game_config(function(response)
    if not response or not response.ok or type(response.data) ~= "table" then
      ctx.gameBalanceStatus = "offline-defaults"
      return
    end
    local public_config = response.data.config
    if type(public_config) ~= "table" or type(public_config.game_balance) ~= "table" then
      ctx.gameBalanceStatus = "bundled-defaults"
      return
    end
    local ok_balance = pcall(
      game_balance.apply,
      public_config.game_balance,
      public_config.game_balance_version
    )
    ctx.gameBalanceStatus = ok_balance and "remote-loaded" or "bundled-defaults"
    ctx.gameBalanceVersion = tonumber(public_config.game_balance_version) or 0
  end)
  supabase.set_snapshot_provider(build_cloud_snapshot)
  ctx.bootSyncPending = supabase.is_signed_in()
  ctx.bootSyncTimer = 0.25
  ctx.livePullTimer = 4.0
  ctx.lastLocalMutationAt = 0
  ctx.stateSavedAt = 0
  ctx.sv = slot_view.new()
  ctx.bv = battle_view.new()
  ctx.previewUnits = {
    units_mod.create_unit("ironclad", 0, 2),
    units_mod.create_unit("sunblade", 1, 2),
    units_mod.create_unit("skirmisher", 2, 0),
    units_mod.create_unit("arcanist", 0, 0),
  }
end

local STAGE_BIOMES = {
  [1] = "ancient_forest", [4] = "void_realm", [7] = "volcanic_lands", [10] = "frozen_kingdom",
  [13] = "sky_citadel", [16] = "sunken_sanctum", [19] = "obsidian_caldera", [22] = "starlight_nexus",
}

local INPUT_MAX = { rename = 18, authUser = 18, heroName = 18, authPass = 32, pwCur = 32, pwNew = 32, bio = 48, armyCode = 120, bugText = 240, cloudEmail = 80, cloudPass = 64, cloudUser = 18, delDetails = 240, delConfirm = 16 }
local INPUT_LABELS = {
  rename = "Username", bio = "Bio", heroName = "Hero Name", armyCode = "Army Code",
  bugText = "Bug Report", cloudUser = "Username", cloudEmail = "Email", cloudPass = "Password",
  delDetails = "Details", delConfirm = "Type DELETE",
}

local function set_text_focus(key)
  ctx.textFocus = key
  if key == nil then
    ctx.kbDragging = false
    if type(love) == "table" and love.keyboard and love.keyboard.setTextInput then
      pcall(love.keyboard.setTextInput, false)
    end
    return
  end
  if type(love) == "table" and love.keyboard and love.keyboard.setTextInput then
    pcall(love.keyboard.setTextInput, not ctx.floatKb)
  end
end

local function auth_field_order()
  if ctx.cloudGateTab == "signup" then return { "cloudUser", "cloudEmail", "cloudPass" } end
  return { "cloudEmail", "cloudPass" }
end

local function step_auth_focus(dir)
  local order = auth_field_order()
  local cur = 1
  for i, k in ipairs(order) do if k == ctx.textFocus then cur = i break end end
  local nxt = cur + dir
  if nxt < 1 then nxt = #order end
  if nxt > #order then set_text_focus(nil); return end
  set_text_focus(order[nxt])
end

local function append_input_char(ch)
  if not ctx.textFocus or ctx.inputs[ctx.textFocus] == nil then return end
  local cur = ctx.inputs[ctx.textFocus]
  local lim = INPUT_MAX[ctx.textFocus] or 48
  if #cur + #ch <= lim then ctx.inputs[ctx.textFocus] = cur .. ch end
end

local function backspace_input()
  if not ctx.textFocus then return end
  local cur = ctx.inputs[ctx.textFocus] or ""
  if #cur == 0 then return end
  local i = #cur
  while i > 1 do
    local b = cur:byte(i)
    if b >= 128 and b <= 191 then i = i - 1 else break end
  end
  ctx.inputs[ctx.textFocus] = cur:sub(1, i - 1)
end

local function draw_floating_kb(fx, fy, fw, fh)
  if not ctx.textFocus then return end
  local is_auth = (ctx.screen == "auth")
  if not ctx.floatKb then
    if is_auth then return end
    -- Compact top floating preview bar so system keyboard NEVER hides what you're typing in modals!
    local bw, bh = math.min(620, fw - 24), 40
    local bx, by = (VW - bw) / 2, 6
    ui_w.rect_bevel(bx, by, bw, bh, { 0.05, 0.08, 0.14, 0.97 }, P.gold, P.plumDark, P.gold)
    local lbl = INPUT_LABELS[ctx.textFocus] or "Input"
    local val = ctx.inputs[ctx.textFocus] or ""
    if ctx.textFocus == "cloudPass" and not ctx.showPass then val = string.rep("*", #val) end
    love.graphics.setColor(P.gold); love.graphics.print(lbl .. ":", bx + 10, by + 12)
    love.graphics.setColor(0.95, 0.97, 1.0); love.graphics.print(val .. "_", bx + 92, by + 12)
    ui_w.button(ctx.ui, "fkb_open", bx + bw - 144, by + 7, 74, 26, "Float KB", { style = "sky", onClick = function()
      ctx.floatKb = true
      if type(love) == "table" and love.keyboard and love.keyboard.setTextInput then pcall(love.keyboard.setTextInput, false) end
      audio.play("click")
    end })
    ui_w.button(ctx.ui, "fkb_done_top", bx + bw - 64, by + 7, 56, 26, "Done", { style = "gold", onClick = function() set_text_focus(nil); audio.play("click") end })
    return
  end

  -- Built-in draggable semi-transparent Floating QWERTY Keyboard!
  local kw, kh = 540, 206
  local min_x, max_x = fx + 4, fx + fw - kw - 4
  local min_y, max_y = fy + 4, fy + fh - kh - 4
  ctx.kbX = math.max(min_x, math.min(max_x, ctx.kbX or 210))
  ctx.kbY = math.max(min_y, math.min(max_y, ctx.kbY or 308))
  local kx, ky = ctx.kbX, ctx.kbY

  -- Outer translucent shell + drag handle bar
  love.graphics.setColor(0, 0, 0, 0.55)
  love.graphics.rectangle("fill", kx + 3, ky + 4, kw, kh, 6, 6)
  ui_w.rect_bevel(kx, ky, kw, kh, { 0.05, 0.08, 0.14, 0.94 }, P.gold, P.plumDark, P.gold)
  -- Drag strip
  love.graphics.setColor(0.11, 0.16, 0.25, 0.98)
  love.graphics.rectangle("fill", kx + 2, ky + 2, kw - 4, 26)
  local lbl = INPUT_LABELS[ctx.textFocus] or "Input"
  love.graphics.setColor(P.goldLight); love.graphics.print(":: DRAG  [" .. lbl .. "]", kx + 10, ky + 8)
  ui_w.button(ctx.ui, "fkb_sys", kx + kw - 196, ky + 4, 62, 22, "Sys KB", { style = "parch", onClick = function()
    ctx.floatKb = false
    if type(love) == "table" and love.keyboard and love.keyboard.setTextInput then pcall(love.keyboard.setTextInput, true) end
    audio.play("click")
  end })
  ui_w.button(ctx.ui, "fkb_clr", kx + kw - 128, ky + 4, 54, 22, "Clear", { style = "crimson", onClick = function()
    if ctx.textFocus and ctx.inputs[ctx.textFocus] ~= nil then ctx.inputs[ctx.textFocus] = "" end
    audio.play("click")
  end })
  ui_w.button(ctx.ui, "fkb_done", kx + kw - 68, ky + 4, 62, 22, "Done", { style = "gold", onClick = function()
    set_text_focus(nil); audio.play("click")
  end })
  ctx.kbDragRect = { x = kx, y = ky, w = kw - 202, h = 28 }

  -- Row 1: Digits + email/password symbols
  local row1 = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "@", ".", "_", "-" }
  local bw1 = 35
  local sx1 = kx + 11
  for i, ch in ipairs(row1) do
    ui_w.button(ctx.ui, "fk1_" .. i, sx1 + (i - 1) * (bw1 + 2), ky + 34, bw1, 29, ch, { style = "parch", onClick = function() append_input_char(ch) end })
  end

  -- Row 2: QWERTYUIOP
  local row2 = { "q", "w", "e", "r", "t", "y", "u", "i", "o", "p" }
  local bw2 = 46
  local sx2 = kx + 29
  for i, ch in ipairs(row2) do
    local out = ctx.kbShift and ch:upper() or ch
    ui_w.button(ctx.ui, "fk2_" .. i, sx2 + (i - 1) * (bw2 + 2), ky + 67, bw2, 30, out, { style = "parch", onClick = function() append_input_char(out) end })
  end

  -- Row 3: ASDFGHJKL
  local row3 = { "a", "s", "d", "f", "g", "h", "j", "k", "l" }
  local sx3 = kx + 52
  for i, ch in ipairs(row3) do
    local out = ctx.kbShift and ch:upper() or ch
    ui_w.button(ctx.ui, "fk3_" .. i, sx3 + (i - 1) * (bw2 + 2), ky + 101, bw2, 30, out, { style = "parch", onClick = function() append_input_char(out) end })
  end

  -- Row 4: Shift + ZXCVBNM + Backspace
  ui_w.button(ctx.ui, "fk_sh", kx + 11, ky + 135, 68, 30, ctx.kbShift and "SHIFT*" or "Shift", { active = ctx.kbShift, style = "sky", onClick = function() ctx.kbShift = not ctx.kbShift; audio.play("click") end })
  local row4 = { "z", "x", "c", "v", "b", "n", "m" }
  local sx4 = kx + 83
  for i, ch in ipairs(row4) do
    local out = ctx.kbShift and ch:upper() or ch
    ui_w.button(ctx.ui, "fk4_" .. i, sx4 + (i - 1) * (bw2 + 2), ky + 135, bw2, 30, out, { style = "parch", onClick = function() append_input_char(out) end })
  end
  ui_w.button(ctx.ui, "fk_bs", kx + 422, ky + 135, 107, 30, "DEL", { style = "crimson", onClick = function() backspace_input() end })

  -- Row 5: Quick actions (.com, !, Space, Prev, Next)
  ui_w.button(ctx.ui, "fk_dotcom", kx + 11, ky + 169, 64, 29, ".com", { style = "parch", onClick = function() append_input_char(".com") end })
  ui_w.button(ctx.ui, "fk_bang", kx + 79, ky + 169, 36, 29, "!", { style = "parch", onClick = function() append_input_char("!") end })
  ui_w.button(ctx.ui, "fk_hash", kx + 119, ky + 169, 36, 29, "#", { style = "parch", onClick = function() append_input_char("#") end })
  ui_w.button(ctx.ui, "fk_sp", kx + 159, ky + 169, 178, 29, "SPACE", { style = "parch", onClick = function() append_input_char(" ") end })
  if is_auth then
    ui_w.button(ctx.ui, "fk_prev", kx + 341, ky + 169, 60, 29, "Prev", { style = "parch", onClick = function() step_auth_focus(-1) end })
    ui_w.button(ctx.ui, "fk_next", kx + 405, ky + 169, 60, 29, "Next", { style = "sky", onClick = function() step_auth_focus(1) end })
    ui_w.button(ctx.ui, "fk_ok", kx + 469, ky + 169, 60, 29, "OK", { style = "gold", onClick = function() set_text_focus(nil) end })
  else
    ui_w.button(ctx.ui, "fk_ok", kx + 341, ky + 169, 188, 29, "DONE", { style = "gold", onClick = function() set_text_focus(nil) end })
  end
end

build_cloud_snapshot = function()
  local acc = ctx.account or accounts.get_active()
  local slots = {}
  for s = 1, 3 do
    local d = save.load_run(s)
    if d then slots["slot" .. s] = d end
  end
  if ctx.state then slots.active = { version = save.VERSION, savedAt = os.time(), run = ctx.state } end
  return {
    meta = ctx.meta or {},
    accountSnapshot = {
      username = acc.username, avatar = acc.avatar, frameColor = acc.frameColor,
      titleBadge = acc.titleBadge, bio = acc.bio, level = acc.level, xp = acc.xp,
      embers = acc.embers, bankedGems = acc.bankedGems or 0, bankedCoins = acc.bankedCoins or 0,
      ownedItems = acc.ownedItems or {}, equippedTheme = acc.equippedTheme, equippedSword = acc.equippedSword,
      activeCustomHeroId = acc.activeCustomHeroId, starterHeroId = acc.starterHeroId,
      purchaseHistory = acc.purchaseHistory or {}, stats = acc.stats or {},
    },
    customHeroes = custom_heroes.load_all(),
    saveSlots = slots,
    audioPrefs = audio.get_state(),
    bugReports = accounts.load_bugs(),
    -- Include ALL local battle reports (including Guest history) when migrating/syncing!
    battleReports = save.load_battle_reports(nil),
  }
end

apply_cloud_snapshot = function(snap)
  if type(snap) ~= "table" then return end
  if type(snap.meta) == "table" and next(snap.meta) ~= nil then
    for k, v in pairs(snap.meta) do ctx.meta[k] = v end
    save.save_meta(ctx.meta)
  end
  local a = type(snap.accountSnapshot) == "table" and snap.accountSnapshot or {}
  local p = type(snap.profile) == "table" and snap.profile or {}
  if next(a) ~= nil or next(p) ~= nil then
    local acc = ctx.account or accounts.get_active()
    for k, v in pairs(a) do acc[k] = v end
    if not a.username and p.username then acc.username = p.username end
    if not a.avatar and p.avatar then acc.avatar = p.avatar end
    if not a.frameColor and p.frame_color then acc.frameColor = p.frame_color end
    if not a.titleBadge and p.title_badge then acc.titleBadge = p.title_badge end
    if not a.bio and p.bio then acc.bio = p.bio end
    if not a.level and p.level then acc.level = p.level end
    if not a.xp and p.xp then acc.xp = p.xp end
    -- Trust cloud Embers, Gems, Coins, Level & XP verbatim so PC & Mobile stay 100% in sync!
    local ce = a.embers
    if ce == nil then ce = p.embers end
    if ce ~= nil then
      acc.embers = math.max(0, math.floor(tonumber(ce) or 0))
      ctx.meta.embers = acc.embers
    end
    local cg = (a.bankedGems ~= nil) and a.bankedGems or p.banked_gems
    if cg ~= nil then acc.bankedGems = math.max(0, math.floor(tonumber(cg) or 0)) end
    local cc = (a.bankedCoins ~= nil) and a.bankedCoins or p.banked_coins
    if cc ~= nil then acc.bankedCoins = math.max(0, math.floor(tonumber(cc) or 0)) end
    local clv = (p.level ~= nil and (tonumber(p.level) or 0) >= (tonumber(a.level) or 0)) and p.level or a.level
    if clv ~= nil then acc.level = math.max(1, math.floor(tonumber(clv) or 1)) end
    local cxp = (p.xp ~= nil and (tonumber(p.level) or 0) >= (tonumber(a.level) or 0)) and p.xp or a.xp
    if cxp ~= nil then acc.xp = math.max(0, math.floor(tonumber(cxp) or 0)) end
    if a.equippedTheme or p.equipped_theme then acc.equippedTheme = a.equippedTheme or p.equipped_theme end
    if a.equippedSword or p.equipped_sword then acc.equippedSword = a.equippedSword or p.equipped_sword end
    accounts.save(acc)
    ctx.account = acc
    ctx.meta.equippedSword = store_cat.get_sword(acc.equippedSword)
    P.apply_theme(store_cat.get_theme(acc.equippedTheme))
    save.save_meta(ctx.meta)
  end
  if type(snap.saveSlots) == "table" then
    for s = 1, 3 do
      local sd = snap.saveSlots["slot" .. s]
      if type(sd) == "table" and sd.run then save.save_run(s, sd.run) end
    end
    if type(snap.saveSlots.active) == "table" and snap.saveSlots.active.run then
      save.save_run(snap.saveSlots.active.run.saveSlot or 1, snap.saveSlots.active.run)
    end
    -- Refresh live in-memory run state when idle in prep so Coins/Gems/Gold/Units sync LIVE,
    -- while NEVER silently changing the player's active arena/map mid-session!
    if ctx.state and ctx.screen == "prep" and not (ctx.sv and ctx.sv.spinning) then
      local slot_num = ctx.state.saveSlot or 1
      local cand = snap.saveSlots.active
      if not (type(cand) == "table" and cand.run and (cand.run.saveSlot or 1) == slot_num) then
        cand = snap.saveSlots["slot" .. slot_num]
      end
      if type(cand) == "table" and cand.run and (tonumber(cand.savedAt) or 0) > (ctx.stateSavedAt or 0) then
        local cur_biome = (ctx.state.arenaMap and ctx.state.arenaMap.biomeId) or ctx.state.preferredBiome
        local cur_map = ctx.state.arenaMap
        local cur_prog_by = ctx.state.arenaProgressByBiome
        local cur_node_id = ctx.state.activeMapNodeId
        local cur_map_wave = ctx.state.activeMapWave
        local cand_biome = (cand.run.arenaMap and cand.run.arenaMap.biomeId) or cand.run.preferredBiome
        local same_arena = (not cur_biome) or (not cand_biome) or (cur_biome == cand_biome)
        -- Only apply full run replacement if it's the SAME arena (never auto-swap maps on a 4s poll!)
        if same_arena then
          ctx.state = cand.run
          ctx.state.preferredBiome = cur_biome or cand_biome or "ancient_forest"
          if cur_map and cur_map.cleared and next(cur_map.cleared) ~= nil then
            if not (ctx.state.arenaMap and ctx.state.arenaMap.cleared and next(ctx.state.arenaMap.cleared) ~= nil) then
              ctx.state.arenaMap = cur_map
            end
          end
          if cur_prog_by and not ctx.state.arenaProgressByBiome then
            ctx.state.arenaProgressByBiome = cur_prog_by
          end
          ctx.stateSavedAt = tonumber(cand.savedAt) or os.time()
          units_mod.sync_uid_counter(ctx.state.units)
          if ctx.state.units and ctx.state.units[1] then
            local found_sel = false
            for _, u in ipairs(ctx.state.units) do if u.uid == ctx.selectedUid then found_sel = true; break end end
            if not found_sel then ctx.selectedUid = ctx.state.units[1].uid end
          end
        else
          -- Still keep active currencies/economy untouched & preserve local arena lock!
          ctx.state.preferredBiome = cur_biome
          if cur_map then ctx.state.arenaMap = cur_map end
          if cur_node_id then ctx.state.activeMapNodeId = cur_node_id end
          if cur_map_wave then ctx.state.activeMapWave = cur_map_wave end
        end
      end
    end
  end
  if type(snap.customHeroes) == "table" then
    custom_heroes.replace_all(snap.customHeroes)
  end
  if type(snap.bugReports) == "table" then
    accounts.replace_bugs(snap.bugReports)
  end
  if type(snap.audioPrefs) == "table" and next(snap.audioPrefs) ~= nil then
    if type(snap.audioPrefs.masterVol) == "number" then audio.set_master(snap.audioPrefs.masterVol); ctx.meta.settings.masterVol = snap.audioPrefs.masterVol end
    if type(snap.audioPrefs.sfxEnabled) == "boolean" then ctx.meta.settings.sfxEnabled = snap.audioPrefs.sfxEnabled end
    if type(snap.audioPrefs.musicEnabled) == "boolean" then ctx.meta.settings.musicEnabled = snap.audioPrefs.musicEnabled end
    save.save_meta(ctx.meta)
  end
  if type(snap.battleReports) == "table" and #snap.battleReports > 0 then
    save.merge_battle_reports(snap.battleReports)
  end
end

local function start_new_run()
  local is_mp = (ctx.menuMode == "mp_hotseat")
  local mode_arg = (ctx.menuMode == "infinite" or is_mp) and "campaign" or ctx.menuMode
  ctx.state = run_mgr.new_run({
    mode = mode_arg,
    commanderId = ctx.menuCmd,
    saveSlot = ctx.menuSlot,
  }, ctx.meta)
  ctx.state.endless = (ctx.menuMode == "infinite")
  ctx.state.preferredBiome = ctx.menuBiome or STAGE_BIOMES[ctx.menuStartStage] or "ancient_forest"
  ctx.state.deployedStoreHeroes = {}
  -- Spawn equipped Store Starter Hero FIRST so higher-arena bonus units never crowd it out!
  do
    local acc = ctx.account or accounts.get_active()
    if acc and acc.starterHeroId and accounts.owns(acc, acc.starterHeroId) then
      local sh = store_cat.find(acc.starterHeroId)
      if sh and sh.type == "character" and sh.unitId and #ctx.state.units < ctx.state.armyCap then
        local col = (sh.unitId == "arcanist" or sh.unitId == "skirmisher") and 0 or 2
        local su = units_mod.create_unit(sh.unitId, 0, col, { advanced = true })
        su.name = sh.name
        su.storeHeroId = sh.id
        su.currentHp = units_mod.compute_effective_stats(su, ctx.state.relics).maxHp
        ctx.state.units[#ctx.state.units + 1] = su
        ctx.state.deployedStoreHeroes[#ctx.state.deployedStoreHeroes + 1] = sh.id
      end
    end
  end
  if mode_arg == "campaign" and ctx.menuStartStage > 1 then
    ctx.state.wave = math.min(12, ctx.menuStartStage)
    local tier = math.floor((math.min(12, ctx.menuStartStage) - 1) / 3) -- 1=Cavern, 2=Canyon, 3=Frost
    ctx.state.economy.gold = ctx.state.economy.gold + tier * 60
    ctx.state.economy.gems = (ctx.state.economy.gems or 0) + tier
    ctx.state.economy.coins = (ctx.state.economy.coins or 0) + tier * 2
    ctx.state.economy.rerolls = ctx.state.economy.rerolls + tier
    local bonus_pool = { "ironclad", "skirmisher", "arcanist", "wisp" }
    for i = 1, math.min(#bonus_pool, tier + 1) do
      if #ctx.state.units < ctx.state.armyCap then
        local u = units_mod.create_unit(bonus_pool[i], (i % 3), i <= 2 and 2 or 0, { advanced = tier >= 2 })
        u.stars = math.min(3, 1 + (tier >= 2 and 1 or 0))
        u.readyToEvolve = (tier >= 2)
        u.currentHp = units_mod.compute_effective_stats(u, ctx.state.relics).maxHp
        ctx.state.units[#ctx.state.units + 1] = u
      end
    end
  end
  ctx.state.arenaMap = arena_maps.create_progress(ctx.state.preferredBiome)
  do
    local acc = ctx.account or accounts.get_active()
    if acc and ((acc.bankedGems or 0) > 0 or (acc.bankedCoins or 0) > 0) then
      ctx.state.economy.gems = (ctx.state.economy.gems or 0) + math.floor(acc.bankedGems or 0)
      ctx.state.economy.coins = (ctx.state.economy.coins or 0) + math.floor(acc.bankedCoins or 0)
      acc.bankedGems = 0; acc.bankedCoins = 0
      accounts.save(acc)
    end
  end
  if is_mp then
    ctx.mpState = { round = 1, p1Wins = 0, p2Wins = 0, turn = 1, p1Units = nil }
    ctx.state.economy.gold = 95
    ctx.state.economy.rerolls = 3
    notify("2P Duel R1: Player 1 Draft!")
  else
    ctx.mpState = nil
  end
  ctx.selectedUid = ctx.state.units[1] and ctx.state.units[1].uid or nil
  ctx.absorbMode, ctx.wildMode, ctx.nudgeMode, ctx.rotateMode = false, false, false, false
  ctx.modal = nil; ctx.paused = false; ctx.combatSim = nil; set_text_focus(nil)
  ctx.screen = "prep"
  audio.set_track("prep")
  audio.stop_music()
  save.save_run(ctx.state.saveSlot, ctx.state)
  audio.play("click")
end

local function load_saved_slot(slot)
  local loaded = save.load_run(slot)
  if not loaded then notify("Slot " .. slot .. " is empty."); return end
  ctx.state = loaded.run
  ctx.stateSavedAt = tonumber(loaded.savedAt) or os.time()
  if not ctx.state.arenaMap then
    ctx.state.arenaMap = arena_maps.create_progress(ctx.state.preferredBiome or "ancient_forest")
  end
  if ctx.state.economy and ctx.state.economy.bandages == nil then
    ctx.state.economy.bandages = 0
  end
  units_mod.sync_uid_counter(ctx.state.units)
  ctx.selectedUid = ctx.state.units[1] and ctx.state.units[1].uid or nil
  ctx.modal = nil; ctx.paused = false; ctx.combatSim = nil; ctx.emoteOpen = false
  ctx.screen = "prep"
  audio.set_track("prep")
  audio.stop_music()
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
  audio.set_track("prep")
  audio.stop_music()
  audio.play("spin")
  slot_view.trigger_spin(ctx.sv, function()
    local res = run_mgr.spin(ctx.state, ctx.meta)
    if res.ok then
      if #res.evaluation.wins > 0 then
        local sr = ctx.slotRect or { x = 10, y = 48, w = 250, h = 224 }
        slot_view.trigger_sparks(ctx.sv, res.evaluation.matchedCells, sr.x, sr.y, sr.w, sr.h)
        audio.play(res.evaluation.wins[1].kind == "jackpot" and "jackpot" or "match")
        if res.spawned and #res.spawned > 0 then
          local ar = ctx.arenaRect or { x = 280, y = 54, w = 606, h = 278 }
          battle_view.trigger_beam(ctx.bv, ar.x + ar.w * 0.5, res.spawned[1].advanced and P.sky or P.gold)
        end
      end
      if res.fortuneTriggered then notify("Fortune Spin: Wild Guaranteed!") end
      ctx.stateSavedAt = os.time()
      save.save_run(ctx.state.saveSlot, ctx.state)
      supabase.schedule_sync(build_cloud_snapshot)
    end
  end)
end

local function find_free_deploy_cell(pref_col)
  local cols = { pref_col or 2, 2, 1, 0 }
  local seen_c = {}
  for _, c in ipairs(cols) do
    if not seen_c[c] then
      seen_c[c] = true
      for _, r in ipairs({ 1, 0, 2 }) do
        local occ = false
        for _, u in ipairs((ctx.state and ctx.state.units) or {}) do
          if u.row == r and u.col == c then occ = true; break end
        end
        if not occ then return r, c end
      end
    end
  end
  return 1, pref_col or 1
end

local function dedupe_unit_positions(list)
  local used = {}
  for _, u in ipairs(list or {}) do
    local c = math.max(0, math.min(2, math.floor((u.col or 1) + 0.5)))
    local r = math.max(0, math.min(2, math.floor((u.row or 1) + 0.5)))
    if used[c .. ":" .. r] then
      local placed = false
      for _, cc in ipairs({ 2, 1, 0 }) do
        for _, rr in ipairs({ 1, 0, 2 }) do
          if not used[cc .. ":" .. rr] then c, r = cc, rr; placed = true; break end
        end
        if placed then break end
      end
    end
    u.col, u.row = c, r
    used[c .. ":" .. r] = true
  end
end

local function sync_deploy_limit_flags()
  if not ctx.state or not ctx.state.units then return end
  local n = #ctx.state.units
  if n == 0 then ctx.state.deployLimit = nil; return end
  local lim = tonumber(ctx.state.deployLimit)
  if not lim or lim >= n then
    ctx.state.deployLimit = nil
    for _, u in ipairs(ctx.state.units) do u.benched = false end
  else
    lim = math.max(1, math.floor(lim))
    ctx.state.deployLimit = lim
    for i, u in ipairs(ctx.state.units) do
      u.benched = (i > lim)
    end
  end
end

local function ensure_new_unit_active(u)
  if not ctx.state or not ctx.state.units then return end
  if u then u.benched = false end
  local lim = tonumber(ctx.state.deployLimit)
  if lim then
    local new_lim = math.floor(lim) + 1
    if new_lim >= #ctx.state.units then
      ctx.state.deployLimit = nil
    else
      ctx.state.deployLimit = new_lim
      -- Move the newly deployed/forged hero inside the active slice so it ALWAYS shows & fights!
      if u then
        for i, x in ipairs(ctx.state.units) do
          if x.uid == u.uid and i > new_lim then
            table.remove(ctx.state.units, i)
            table.insert(ctx.state.units, new_lim, u)
            break
          end
        end
      end
    end
  end
  sync_deploy_limit_flags()
  dedupe_unit_positions(ctx.state.units)
end

local function get_active_units()
  if not ctx.state or not ctx.state.units then return {} end
  local n = #ctx.state.units
  if n == 0 then return {} end
  local lim = tonumber(ctx.state.deployLimit)
  if lim and lim >= 1 and lim < n then
    local out = {}
    local cap = math.floor(lim)
    for i = 1, cap do out[i] = ctx.state.units[i] end
    return out
  end
  local pool = {}
  for _, u in ipairs(ctx.state.units) do if not u.benched then pool[#pool + 1] = u end end
  if #pool == 0 then pool[1] = ctx.state.units[1] end
  return pool
end

local function set_deploy_limit(lim)
  if not ctx.state then return end
  if not lim or lim >= #ctx.state.units then
    ctx.state.deployLimit = nil
    sync_deploy_limit_flags()
    dedupe_unit_positions(ctx.state.units)
    notify("ALL " .. #ctx.state.units .. " heroes set to fight!")
  else
    ctx.state.deployLimit = math.max(1, math.min(#ctx.state.units, math.floor(lim)))
    sync_deploy_limit_flags()
    dedupe_unit_positions(get_active_units())
    notify(ctx.state.deployLimit .. " hero(es) fighting · rest benched")
  end
  audio.play("click")
  save.save_run(ctx.state.saveSlot, ctx.state)
end

local function remove_deployed_unit(uid)
  if not ctx.state or not ctx.state.units or ctx.screen ~= "prep" then return false, "Can only remove before fighting starts." end
  if #ctx.state.units <= 1 then return false, "Keep at least 1 hero in your squad." end
  for i, u in ipairs(ctx.state.units) do
    if u.uid == uid then
      if u.locked then return false, "Unlock this hero first to remove it." end
      local removed = table.remove(ctx.state.units, i)
      if removed.storeHeroId and ctx.state.deployedStoreHeroes then
        for j = #ctx.state.deployedStoreHeroes, 1, -1 do
          if ctx.state.deployedStoreHeroes[j] == removed.storeHeroId then
            table.remove(ctx.state.deployedStoreHeroes, j)
          end
        end
      end
      if ctx.state.deployLimit and ctx.state.deployLimit >= #ctx.state.units then
        ctx.state.deployLimit = nil
      end
      sync_deploy_limit_flags()
      dedupe_unit_positions(ctx.state.units)
      if ctx.selectedUid == uid and ctx.state.units[1] then
        ctx.selectedUid = ctx.state.units[math.min(i, #ctx.state.units)].uid
      end
      ctx.stateSavedAt = os.time()
      save.save_run(ctx.state.saveSlot, ctx.state)
      sync_cloud_now()
      return true, removed
    end
  end
  return false, "Hero not found."
end

local function replace_unit_with_hero(target_uid, hero, is_store)
  if not ctx.state or not ctx.state.units or ctx.screen ~= "prep" then return false, "Can only replace before fighting starts." end
  for i, old_u in ipairs(ctx.state.units) do
    if old_u.uid == target_uid then
      if old_u.locked then return false, "Unlock this hero first to replace it." end
      if old_u.storeHeroId and ctx.state.deployedStoreHeroes then
        for j = #ctx.state.deployedStoreHeroes, 1, -1 do
          if ctx.state.deployedStoreHeroes[j] == old_u.storeHeroId then
            table.remove(ctx.state.deployedStoreHeroes, j)
          end
        end
      end
      local nu
      if is_store then
        nu = units_mod.create_unit(hero.unitId or "vanguard", old_u.row or 0, old_u.col or 2, { advanced = true })
        nu.name = hero.name
        nu.storeHeroId = hero.id
        nu.currentHp = units_mod.compute_effective_stats(nu, ctx.state.relics).maxHp
        ctx.state.deployedStoreHeroes = ctx.state.deployedStoreHeroes or {}
        if not has(ctx.state.deployedStoreHeroes, hero.id) then
          ctx.state.deployedStoreHeroes[#ctx.state.deployedStoreHeroes + 1] = hero.id
        end
      else
        nu = custom_heroes.build_unit(hero, old_u.row or 0, old_u.col or 2)
      end
      nu.benched = old_u.benched and true or false
      ctx.state.units[i] = nu
      ctx.selectedUid = nu.uid
      ctx.stateSavedAt = os.time()
      save.save_run(ctx.state.saveSlot, ctx.state)
      sync_cloud_now()
      return true, nu
    end
  end
  return false, "Target slot not found."
end

local function tag_in_reserve(in_unit, mode)
  if ctx.screen ~= "combat" or not ctx.combatSim or ctx.combatSim.done then return end
  local tag_opts = { metaUnlocks = ctx.meta.unlocks or {}, equippedSword = ctx.meta.equippedSword }
  local ok, res
  if mode == "deploy" then
    ok, res = combat_mod.deploy_reserve_ally(ctx.combatSim, in_unit, ctx.state.relics, tag_opts)
  else
    ok, res = combat_mod.swap_ally(ctx.combatSim, ctx.selectedUid, in_unit, ctx.state.relics, tag_opts)
  end
  if not ok then notify(res); return end
  ctx.selectedUid = in_unit.uid
  audio.play("evolve")
  local ar = ctx.arenaRect or { x = 280, y = 54, w = 606, h = 278 }
  local cur_biome = (ctx.state and ctx.state.arenaMap and ctx.state.arenaMap.biomeId) or (ctx.state and ctx.state.preferredBiome) or "ancient_forest"
  local px, py = battle_view.cell_center(ar.x, ar.y, ar.w, ar.h, res.x, res.y, cur_biome)
  battle_view.burst(ctx.bv, px, py, P.jade, 12)
  notify(in_unit.name .. " tagged in!")
end

local function start_combat()
  if ctx.screen ~= "prep" or ctx.sv.spinning or #ctx.state.units == 0 then return end
  ctx.absorbMode, ctx.wildMode, ctx.nudgeMode, ctx.rotateMode = false, false, false, false
  ctx.emoteOpen = false
  ctx.modal = nil; ctx.paused = false
  local active_squad = get_active_units()
  if ctx.mpState and ctx.mpState.turn == 1 then
    ctx.mpState.p1Units = active_squad
    ctx.mpState.turn = 2
    ctx.state.units = { units_mod.create_unit("ironclad", 1, 2) }
    ctx.state.deployLimit = nil
    ctx.state.economy.gold = 95 + (ctx.mpState.round - 1) * 15
    ctx.state.economy.rerolls = 3
    ctx.selectedUid = ctx.state.units[1].uid
    notify("2P Duel R" .. ctx.mpState.round .. ": Player 2 Draft!")
    audio.play("click")
    return
  end
  local full_units = ctx.state.units
  if ctx.mpState and ctx.mpState.turn == 2 and ctx.mpState.p1Units then
    local rival_map = { vanguard = "shieldbearer", sunblade = "shieldbearer", ironclad = "shieldbearer", skirmisher = "archer", arcanist = "disruptor", warg = "assassin", wisp = "healer" }
    local sp = {}
    for _, u in ipairs(active_squad) do
      sp[#sp + 1] = { id = rival_map[u.baseId] or "shieldbearer", row = u.row or 1, col = 4 - math.min(1, u.col or 0) }
    end
    local wdef = { wave = ctx.mpState.round, biome = ctx.state.preferredBiome or "ancient_forest", name = "2P DUEL R" .. ctx.mpState.round, scale = 1.0, goldReward = 0, rerollReward = 0, spawns = sp }
    local rsvc = rng_mod.RngService.restore(ctx.state.rngSnap)
    ctx.combatSim = combat_mod.create_combat_sim(ctx.mpState.p1Units, wdef, ctx.state.relics, rsvc:stream("combat"), { metaUnlocks = ctx.meta.unlocks or {}, equippedSword = ctx.meta.equippedSword })
    ctx.state.rngSnap = rsvc:snapshot()
    audio.set_track("combat"); audio.play("boss")
    ctx.screen = "combat"
    return
  end
  dedupe_unit_positions(active_squad)
  ctx.combatSim = run_mgr.create_combat(ctx.state, ctx.meta, { activeUnits = active_squad })
  ctx.combatAccum = 0
  if #active_squad > 1 then
    local sk_note = (ctx.combatSim.activeSkills and #ctx.combatSim.activeSkills > 0) and (" · Skills: " .. #ctx.combatSim.activeSkills) or ""
    notify(#active_squad .. "/" .. #full_units .. " heroes fighting" .. sk_note, 2.2)
  elseif ctx.combatSim.activeSkills and #ctx.combatSim.activeSkills > 0 then
    notify("Skills active: " .. table.concat(ctx.combatSim.activeSkills, ", "), 2.2)
  end
  local wdef = run_mgr.current_wave_def(ctx.state)
  if wdef.isBoss then audio.set_track("boss"); audio.play("boss") else audio.set_track("combat"); audio.play("click") end
  ctx.screen = "combat"
end

local function drain_events()
  if not ctx.combatSim then return end
  local ar = ctx.arenaRect or { x = 280, y = 54, w = 606, h = 278 }
  local bx, by, bw, bh = ar.x, ar.y, ar.w, ar.h
  local cur_biome = ctx.combatSim.biomeId or (ctx.state and ctx.state.preferredBiome) or "ancient_forest"
  while #ctx.combatSim.events > 0 do
    local ev = table.remove(ctx.combatSim.events, 1)
    local px, py = battle_view.cell_center(bx, by, bw, bh, ev.x or 2, ev.y or 1, cur_biome)
    if ev.type == "clash" then
      battle_view.add_clash(ctx.bv, px, py, ev.color or P.goldLight)
      audio.play("clash")
    elseif ev.type == "slash" then
      battle_view.add_slash(ctx.bv, px, py, ev.dir or 1, ev.color or P.gold)
      audio.play("slash")
    elseif ev.type == "arrow" then
      audio.play("arrow")
    elseif ev.type == "fire" then
      local fy = battle_view.body_y(py, ev.fromBoss)
      battle_view.burst(ctx.bv, px, fy, { 1.0, 0.72, 0.22 }, 2)
      audio.play("fireball")
    elseif ev.type == "fire_impact" then
      local iy = battle_view.body_y(py, ev.isBoss)
      battle_view.add_fire_blast(ctx.bv, px, iy, ev.isBoss and 28 or 22)
    elseif ev.type == "dmg" then
      local hy = battle_view.body_y(py, ev.isBoss)
      battle_view.popup(ctx.bv, px, hy - 8, ev.crit and (ev.amount .. "!!") or ("-" .. ev.amount), ev.crit and P.gold or ev.color, ev.crit)
      if ev.crit then
        ctx.bv.shake = 4
        battle_view.add_fire_blast(ctx.bv, px, hy, 22)
        battle_view.add_lightning(ctx.bv, px, hy - 14, px, hy + 8, P.violet)
        battle_view.add_laser(ctx.bv, bx + 30, hy, px, hy, P.crimson)
        audio.play("crit")
      elseif ev.blocked or ev.shielded then
        audio.play("shield")
      else
        audio.play("hit")
      end
    elseif ev.type == "heal" then
      battle_view.popup(ctx.bv, px, battle_view.body_y(py, ev.isBoss) - 8, "+" .. ev.amount, P.jade, false)
      audio.play("heal")
    elseif ev.type == "revive" then
      battle_view.add_pillar(ctx.bv, px, py, P.jade)
      battle_view.burst(ctx.bv, px, battle_view.body_y(py, ev.isBoss), P.jade, 18)
      battle_view.popup(ctx.bv, px, battle_view.body_y(py, ev.isBoss) - 8, "REVIVED +" .. ev.amount, P.jade, true)
      audio.play("evolve")
    elseif ev.type == "death" then
      local dy = battle_view.body_y(py, ev.isBoss)
      battle_view.add_fire_blast(ctx.bv, px, dy, 26)
      battle_view.burst(ctx.bv, px, dy, ev.color, 6)
      battle_view.add_gem(ctx.bv, px, py)
      ctx.bv.shake = 3
      audio.play("death")
    elseif ev.type == "shockwave" then
      local sy = battle_view.body_y(py, true)
      battle_view.add_fire_blast(ctx.bv, px, sy, 34)
      battle_view.add_pillar(ctx.bv, px, py, P.crimson)
      audio.play("fireball")
      ctx.bv.shake = 6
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

sync_cloud_now = function()
  ctx.lastLocalMutationAt = os.time()
  ctx.livePullTimer = 4.5
  if not supabase.is_signed_in() then return false end
  return supabase.sync_now(build_cloud_snapshot, function(r)
    if r and r.ok and type(r.wallet) == "table" then
      local w_emb = math.max(0, math.floor(tonumber(r.wallet.embers) or 0))
      ctx.meta.embers = w_emb
      if ctx.account then
        ctx.account.embers = w_emb
        ctx.account.bankedGems = math.max(0, math.floor(tonumber(r.wallet.bankedGems) or 0))
        ctx.account.bankedCoins = math.max(0, math.floor(tonumber(r.wallet.bankedCoins) or 0))
        pcall(accounts.save, ctx.account)
      end
      pcall(save.save_meta, ctx.meta)
    end
  end)
end

local function pull_cloud_now(force)
  if not supabase.is_signed_in() or supabase.is_busy() or supabase.is_dirty() then return false end
  if not force and ctx.lastLocalMutationAt and (os.time() - ctx.lastLocalMutationAt) < 4 then return false end
  local req_stamp = ctx.lastLocalMutationAt or 0
  return supabase.pull_snapshot(function(pr)
    if pr and pr.ok and pr.exists and pr.snapshot then
      if supabase.is_dirty() or (ctx.lastLocalMutationAt or 0) > req_stamp then return end
      if ctx.screen == "combat" then return end
      pcall(apply_cloud_snapshot, pr.snapshot)
    end
  end)
end

function M.update(dt)
  supabase.update(dt)
  posthog.track_screen(ctx.screen)
  if ctx.toastTimer > 0 then
    ctx.toastTimer = math.max(0, ctx.toastTimer - dt)
    if ctx.toastTimer == 0 then ctx.toast = nil end
  end
  if ctx.screen == "splash" then
    local done = hd.load_next_step()
    ctx.splashTimer = ctx.splashTimer - dt
    if done and ctx.splashTimer <= 0.25 then
      ctx.screen = supabase.is_auth_gate_done() and "menu" or "auth"
      audio.set_track("menu"); audio.apply_volume()
      updater.start_check()
    end
    return
  end

  if ctx.bootSyncPending then
    ctx.bootSyncTimer = (ctx.bootSyncTimer or 0.25) - dt
    if ctx.bootSyncTimer <= 0 then
      ctx.bootSyncPending = false
      if supabase.is_signed_in() then
        local st = supabase.get_status()
        if st.dirty then
          sync_cloud_now()
        else
          pull_cloud_now(true)
        end
      end
    end
  elseif supabase.is_signed_in() and ctx.screen ~= "combat" then
    ctx.livePullTimer = (ctx.livePullTimer or 4.0) - dt
    if ctx.livePullTimer <= 0 then
      ctx.livePullTimer = 4.0
      pull_cloud_now(false)
    end
  end

  if ctx.screen == "menu" and not ctx.modal then
    local upd = updater.poll()
    if upd then ctx.modal = { type = "update", info = upd } end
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
      if ctx.mpState and ctx.mpState.turn == 2 then
        local p1_won = (ctx.combatSim.outcome == "win")
        if p1_won then ctx.mpState.p1Wins = ctx.mpState.p1Wins + 1 else ctx.mpState.p2Wins = ctx.mpState.p2Wins + 1 end
        if ctx.mpState.p1Wins >= 2 or ctx.mpState.p2Wins >= 2 or ctx.mpState.round >= 3 then
          ctx.state.result = "victory"
          ctx.state.resultReason = (ctx.mpState.p1Wins > ctx.mpState.p2Wins and "PLAYER 1 WINS! " or "PLAYER 2 WINS! ") .. ctx.mpState.p1Wins .. "-" .. ctx.mpState.p2Wins
          ctx.mpState = nil; audio.set_track("menu"); audio.play("victory"); ctx.screen = "results"
        else
          ctx.mpState.round = ctx.mpState.round + 1; ctx.mpState.turn = 1; ctx.mpState.p1Units = nil
          ctx.state.units = { units_mod.create_unit("vanguard", 1, 2) }
          ctx.state.economy.gold = 95 + ctx.mpState.round * 15; ctx.state.economy.rerolls = 3
          notify((p1_won and "P1" or "P2") .. " takes round! Next: P1 Draft")
          audio.set_track("prep"); ctx.screen = "prep"
        end
        return
      end
      local outcome = ctx.combatSim.outcome
      local total_dmg = 0
      local units_rep = {}
      for _, a in ipairs(ctx.combatSim.allies or {}) do
        local d = math.floor(a.damageDealt or 0)
        total_dmg = total_dmg + d
        units_rep[#units_rep + 1] = { name = a.name, damage = d }
      end
      save.save_battle_report({
        accountId = ctx.account and ctx.account.id or "guest",
        wave = ctx.state.wave,
        mode = ctx.state.mode or "campaign",
        outcome = outcome,
        duration = tonumber(string.format("%.1f", ctx.combatSim.time or 0)),
        totalDmg = total_dmg,
        units = units_rep,
      })
      posthog.capture("battle_finished", { wave = ctx.state.wave, outcome = outcome, mode = ctx.state.mode or "campaign", duration = tonumber(string.format("%.1f", ctx.combatSim.time or 0)) or 0 })
      local map_win_note = nil
      local map_cleared_final = false
      if outcome == "win" and ctx.state.arenaMap and ctx.state.activeMapNodeId then
        local prog = ctx.state.arenaMap
        local m_node = arena_maps.get_node(prog.biomeId, ctx.state.activeMapNodeId)
        local is_boss_n = (m_node and m_node.type == "boss")
        if m_node and m_node.type == "elite" then
          ctx.state.economy.gold = ctx.state.economy.gold + 65
          ctx.state.economy.rerolls = (ctx.state.economy.rerolls or 0) + 1
          ctx.state.economy.essence = (ctx.state.economy.essence or 0) + 1
          map_win_note = "Elite Cleared! +65g · +1R · +1E"
        elseif is_boss_n then
          local new_e = math.max(0, math.floor(tonumber(ctx.meta.embers) or 0)) + 25
          ctx.meta.embers = new_e
          if ctx.account then ctx.account.embers = new_e; accounts.save(ctx.account) end
          save.save_meta(ctx.meta)
          map_win_note = m_node.name .. " Conquered! +25 Emb"
        end
        arena_maps.mark_cleared(prog, ctx.state.activeMapNodeId)
        ctx.state.activeMapNodeId = nil
        ctx.state.activeMapWave = nil
        ctx.state.returnToWorldMap = true
        if is_boss_n and not arena_maps.next_biome(prog.biomeId) and not ctx.state.endless then
          map_cleared_final = true
        end
      end
      local res = run_mgr.finish_combat(ctx.state, ctx.meta, ctx.combatSim)
      sync_deploy_limit_flags()
      dedupe_unit_positions(ctx.state.units)
      if map_cleared_final then
        local emb = 60 + (ctx.state.wave or 1) * 6
        local new_e = math.max(0, math.floor(tonumber(ctx.meta.embers) or 0)) + emb
        ctx.meta.embers = new_e
        ctx.meta.runsPlayed = (ctx.meta.runsPlayed or 0) + 1
        ctx.meta.wins = (ctx.meta.wins or 0) + 1
        if ctx.account then ctx.account.embers = new_e; accounts.save(ctx.account) end
        save.save_meta(ctx.meta)
        save.clear_run(ctx.state.saveSlot)
        ctx.state.result = "victory"
        ctx.state.resultReason = "All 8 Realms Conquered! +" .. emb .. " Embers"
        res = { status = "victory", embers = emb }
      elseif ctx.account and res.embers and res.embers > 0 then
        ctx.account.embers = math.max(0, math.floor(tonumber(ctx.meta.embers) or 0))
        accounts.save(ctx.account)
      end
      if map_win_note and res.status ~= "victory" then notify(map_win_note, 2.4) end
      sync_cloud_now()
      if res.status == "victory" then audio.set_track("menu"); audio.play("level_clear"); ctx.screen = "results"
      elseif res.status == "defeat" then audio.set_track("menu"); audio.play("defeat"); ctx.screen = "results"
      elseif res.status == "reward" then audio.set_track("prep"); audio.play("wave_clear"); ctx.screen = "prep"; ctx.modal = { type = "reward" }
      elseif res.status == "lab_clear" then audio.set_track("prep"); audio.play("wave_clear"); notify("Lab clear in " .. string.format("%.1fs", res.time)); ctx.screen = "prep"
      elseif res.status == "rival_win" then audio.set_track("prep"); notify("Rival defeated! +Essence"); audio.play("wave_clear"); ctx.screen = "prep"
      else audio.set_track("prep"); notify("Wave failed · " .. res.livesLeft .. " lives left"); audio.play("defeat"); ctx.screen = "prep" end
    end
  end
end

local function reconcile_embers()
  local cur = math.max(0, math.floor(tonumber(ctx.meta.embers) or 0))
  ctx.meta.embers = cur
  if ctx.account then ctx.account.embers = cur end
  return cur
end

local function apply_eval_fx(res, label)
  if not res or not res.ok then return end
  if res.fortuneDelta and res.fortuneDelta > 0 then
    notify(label .. " · Fortune +" .. res.fortuneDelta .. "%", 1.4)
  end
  if res.evaluation and res.evaluation.wins and #res.evaluation.wins > 0 then
    local sr = ctx.slotRect or { x = 10, y = 48, w = 250, h = 224 }
    local ar = ctx.arenaRect or { x = 280, y = 54, w = 606, h = 278 }
    slot_view.trigger_sparks(ctx.sv, res.evaluation.matchedCells, sr.x, sr.y, sr.w, sr.h)
    audio.play(res.evaluation.wins[1].kind == "jackpot" and "jackpot" or "match")
    battle_view.trigger_beam(ctx.bv, ar.x + ar.w * 0.5, P.gold)
    notify(label .. ": MATCH! (" .. #res.evaluation.wins .. " line)", 1.8)
  elseif not res.fortuneDelta or res.fortuneDelta == 0 then
    notify(label .. " done!", 1.2)
  end
  if ctx.state then save.save_run(ctx.state.saveSlot, ctx.state) end
end

local function handle_cell_click(idx)
  if ctx.screen ~= "prep" or ctx.sv.spinning then return end
  if ctx.rotateMode then
    local tl = (idx == 1 or idx == 2 or idx == 4 or idx == 5) and idx or (idx == 3 and 2) or (idx >= 7 and 4) or 5
    local res = run_mgr.rotate(ctx.state, ctx.meta, tl)
    if res.ok then audio.play("spin"); apply_eval_fx(res, "Rotated 2x2") else notify(res.reason) end
    ctx.rotateMode = false
  elseif ctx.nudgeMode then
    local res = run_mgr.nudge(ctx.state, ctx.meta, idx)
    if res.ok then audio.play("spin"); apply_eval_fx(res, "Nudged Col " .. res.col) else notify(res.reason) end
    ctx.nudgeMode = false
  elseif ctx.wildMode then
    local res = run_mgr.convert_wild(ctx.state, ctx.meta, idx)
    if res.ok then audio.play("match"); apply_eval_fx(res, "Wild Converted") else notify(res.reason) end
    ctx.wildMode = false
  else
    local res = slot_engine.toggle_lock(ctx.state.slot, idx)
    if res.ok then audio.play("click"); notify(res.locked and "Symbol Locked" or "Unlocked"); save.save_run(ctx.state.saveSlot, ctx.state) else notify(res.reason) end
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

local function draw_modal_title(text, mx, my, mw)
  local prev = love.graphics.getFont and love.graphics.getFont() or nil
  local hf = hd.get_heading_font()
  if hf and love.graphics.setFont then love.graphics.setFont(hf) end
  love.graphics.setColor(P.ink)
  love.graphics.printf(text, mx, my, mw, "center")
  if prev and love.graphics.setFont then love.graphics.setFont(prev) end
end

local function draw_modal(fx, fy, fw, fh)
  local m = ctx.modal
  if not m then return end
  love.graphics.setColor(0.04, 0.05, 0.09, 0.80)
  love.graphics.rectangle("fill", fx or 0, fy or 0, fw or VW, fh or VH)
  -- Block click-through behind modal
  ui_w.hitbox(ctx.ui, "modal_bg", fx or 0, fy or 0, fw or VW, fh or VH, function() end)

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
        if r.status == "world_map" and ctx.state.arenaMap then
          ctx.selMapNodeId = ctx.state.arenaMap.available[1] or ctx.state.arenaMap.currentNodeId
          ctx.modal = { type = "world_map" }
        else
          ctx.modal = (r.status == "map") and { type = "map" } or nil
        end
      end })
    end
    ui_w.button(ctx.ui, "rw_skip", mx + mw - 140, my + mh - 46, 120, 30, "Skip (+20g)", { style = "parch", onClick = function()
      ctx.state.economy.gold = ctx.state.economy.gold + 20
      local r = run_mgr.choose_reward(ctx.state, ctx.meta, { type = "skip" })
      if r.status == "world_map" and ctx.state.arenaMap then
        ctx.selMapNodeId = ctx.state.arenaMap.available[1] or ctx.state.arenaMap.currentNodeId
        ctx.modal = { type = "world_map" }
      else
        ctx.modal = (r.status == "map") and { type = "map" } or nil
      end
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
    local sh = ctx.state and ctx.state.shopState
    if not sh or not sh.offers then
      if ctx.state then
        local rsvc = rng_mod.RngService.restore(ctx.state.rngSnap)
        sh = rewards.generate_shop_offers(ctx.state, rsvc:stream("rewards"), { extraSlot = has(ctx.meta.unlocks, "shop_slot"), discountMult = has(ctx.meta.unlocks, "shop_discount") and 0.85 or 1.0 })
        ctx.state.rngSnap = rsvc:snapshot()
        ctx.state.shopState = sh
      else
        ctx.modal = nil
        return
      end
    end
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
            elseif o.type == "nudge" then ctx.state.economy.nudges = (ctx.state.economy.nudges or 0) + 2
            elseif o.type == "bandage" then
              economy.add_bandages(ctx.state.economy, 2)
              ctx.meta.bandagesCollected = (ctx.meta.bandagesCollected or 0) + 2
              ctx.meta.discoveredBandage = true
              save.save_meta(ctx.meta)
            end
            audio.play("match"); notify("Bought " .. o.name)
            ctx.stateSavedAt = os.time()
            save.save_run(ctx.state.saveSlot, ctx.state)
            sync_cloud_now()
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
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Close", { style = "gold", onClick = function()
      if m.returnToMap and ctx.state and ctx.state.arenaMap then
        ctx.selMapNodeId = ctx.state.arenaMap.available[1] or ctx.state.arenaMap.currentNodeId
        ctx.modal = { type = "world_map" }
      else
        ctx.modal = nil
      end
    end })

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
        local ar = ctx.arenaRect or { x = 280, y = 54, w = 606, h = 278 }
        battle_view.trigger_beam(ctx.bv, ar.x + ar.w * 0.5, P.gold)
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
        local r = run_mgr.take_debt_pact(ctx.state, p.id)
        if r.ok then
          audio.play("boss")
          save.save_run(ctx.state.saveSlot, ctx.state)
          notify(p.name .. " (+" .. math.floor(p.debt * 100) .. "% Debt)")
          ctx.modal = nil
        end
      end })
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Close", { style = "parch", onClick = function() ctx.modal = nil end })

  elseif m.type == "destiny" then
    love.graphics.printf("DESTINY ENGINE  (15g per Wave Modifier)", mx, my + 16, mw, "center")
    for i, dm in ipairs(meta_data.DESTINY_MODS) do
      local bx = mx + 24 + ((i - 1) % 2) * 304
      local by = my + 52 + math.floor((i - 1) / 2) * 86
      ui_w.rect_bevel(bx, by, 288, 72, ctx.state.destinyMod == dm.id and { 1, 0.94, 0.68, 1 } or { 0.96, 0.93, 0.82, 1 }, P.parchLight, P.parchShade, P.plumDark)
      love.graphics.setColor(P.ink); love.graphics.print(dm.name .. (ctx.state.destinyMod == dm.id and " [ACTIVE]" or ""), bx + 10, by + 8)
      love.graphics.setColor(P.inkSoft); love.graphics.printf(dm.desc, bx + 10, by + 28, 268, "left")
    end
    ui_w.button(ctx.ui, "dst_roll", mx + 24, my + mh - 44, 130, 30, ctx.state.destinyRolledThisWave and "Rolled!" or "Roll (15g)", { style = "gold", disabled = ctx.state.destinyRolledThisWave or ctx.state.economy.gold < 15, onClick = function()
      local res = run_mgr.roll_destiny(ctx.state)
      if res.ok then audio.play("match"); save.save_run(ctx.state.saveSlot, ctx.state); notify("Destiny: " .. res.mod.name) else notify(res.reason) end
    end })
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Close", { style = "parch", onClick = function() ctx.modal = nil end })

  elseif m.type == "codex" then
    local disc_u = ctx.meta.discoveredUnits or {}
    local disc_b = ctx.meta.discoveredBosses or {}
    local b_list = content.BOSS_ORDER or { "gatebreaker", "reel_eater", "ash_colossus", "mirror_queen", "time_warden", "cinder_colossus" }
    local total_items = #content.UNIT_ORDER + #b_list + 10
    local found_total = 0
    for _, uid in ipairs(content.UNIT_ORDER) do if has(disc_u, uid) then found_total = found_total + 1 end end
    for _, bid in ipairs(b_list) do if has(disc_b, bid) then found_total = found_total + 1 end end
    local col_pct = math.min(100, math.floor((found_total / math.max(1, total_items)) * 100 + 0.5))

    draw_modal_title("COLLECTION  ·  " .. found_total .. "/" .. total_items .. " (" .. col_pct .. "%)", mx, my + 8, mw)
    local tabs = { { "units", "Units" }, { "enemies", "Villains" }, { "bosses", "Bosses" }, { "cores", "Cores" }, { "synergies", "Synergies" }, { "trophies", "Trophies" } }
    for i, t in ipairs(tabs) do
      ui_w.button(ctx.ui, "ct_" .. t[1], mx + 24 + (i - 1) * 100, my + 36, 94, 24, t[2], { active = ctx.codexTab == t[1], style = "parch", onClick = function() ctx.codexTab = t[1]; ctx.codexSel = nil; audio.play("click") end })
    end
    -- Progress bar matching HTML Collection modal
    ui_w.rect_bevel(mx + 24, my + 65, mw - 48, 8, { 0.12, 0.14, 0.20, 1 }, P.plumDark, P.plumDark, P.plumDark)
    love.graphics.setColor(0.30, 0.80, 0.45, 1)
    love.graphics.rectangle("fill", mx + 25, my + 66, (mw - 50) * (col_pct / 100), 6)

    -- Open two-page spellbook layout
    local lp_x, lp_y, lp_w, lp_h = mx + 24, my + 80, 344, 258
    local rp_x, rp_y, rp_w, rp_h = mx + 378, my + 80, 238, 258
    ui_w.rect_bevel(lp_x, lp_y, lp_w, lp_h, { 0.96, 0.93, 0.82, 1 }, P.parchLight, P.parchShade, P.plumDark)
    ui_w.rect_bevel(rp_x, rp_y, rp_w, rp_h, { 0.94, 0.90, 0.78, 1 }, P.parchLight, P.parchShade, P.plumDark)

    local function draw_hd_or_px(id, cx, cy, fit, alpha, tint)
      local sp = hd.get_sprite(id)
      local r, g, b = tint and tint[1] or 1, tint and tint[2] or 1, tint and tint[3] or 1
      if sp then
        local sf = fit / math.max(sp.w, sp.h)
        love.graphics.setColor(r, g, b, alpha or 1)
        love.graphics.draw(sp.img, sp.quad, cx - sp.w * sf / 2, cy - sp.h * sf / 2, 0, sf, sf)
      else
        local psp = sprites.get(id)
        local sf = fit / math.max(psp:getWidth(), psp:getHeight())
        love.graphics.setColor(r, g, b, alpha or 1)
        love.graphics.draw(psp, cx - psp:getWidth() * sf / 2, cy - psp:getHeight() * sf / 2, 0, sf, sf)
      end
    end

    if ctx.codexTab == "units" then
      local sel_id = (ctx.codexSel and content.UNITS[ctx.codexSel]) and ctx.codexSel or content.UNIT_ORDER[1]
      ctx.codexSel = sel_id
      local cell_w, cell_h = 62, 114
      for i, uid in ipairs(content.UNIT_ORDER) do
        local u = content.UNITS[uid]
        local disc = has(disc_u, uid)
        local col_i, row_i = (i - 1) % 5, math.floor((i - 1) / 5)
        local gx, gy = lp_x + 10 + col_i * (cell_w + 4), lp_y + 12 + row_i * (cell_h + 6)
        local active = (uid == sel_id)
        ui_w.rect_bevel(gx, gy, cell_w, cell_h, active and { 1.0, 0.94, 0.68, 1 } or { 0.14, 0.18, 0.28, 1 }, active and P.gold or (disc and { 0.30, 0.85, 0.48, 1 } or P.plumDark), P.plumDark, active and P.gold or P.plumDark)
        -- Brightened recognizable HD portrait (vibrant when found, soft dusk tint when locked!)
        draw_hd_or_px(uid, gx + cell_w / 2, gy + 46, 52, disc and 1 or 0.88, disc and { 1, 1, 1 } or { 0.56, 0.60, 0.70 })
        -- Top-right status pill so it NEVER overlaps the unit name below!
        love.graphics.setColor(disc and { 0.14, 0.56, 0.28, 0.95 } or { 0.10, 0.13, 0.20, 0.88 })
        love.graphics.rectangle("fill", gx + cell_w - 28, gy + 3, 25, 11)
        love.graphics.setColor(disc and { 0.78, 1.0, 0.84, 1 } or { 0.76, 0.80, 0.88, 1 })
        love.graphics.printf(disc and "OK" or "LCK", gx + cell_w - 28, gy + 2, 25, "center")
        -- Clean single-line unit name box at bottom (zero overlap!)
        local short_name = (u.name:find(" ")) and u.name:match("^([^ ]+)") or u.name
        if #short_name > 8 then short_name = short_name:sub(1, 7) .. "." end
        love.graphics.setColor(active and P.ink or { 0.95, 0.93, 0.88, 1 })
        love.graphics.printf(short_name, gx + 1, gy + 90, cell_w - 2, "center")
        local pick = uid
        ui_w.hitbox(ctx.ui, "cxu_" .. uid, gx, gy, cell_w, cell_h, function() ctx.codexSel = pick; audio.play("click") end)
      end
      -- Right detail inspector page
      local su = content.UNITS[sel_id]
      local sdisc = has(disc_u, sel_id)
      ui_w.rect_bevel(rp_x + 12, rp_y + 12, 62, 62, { 0.10, 0.14, 0.22, 1 }, sdisc and { 0.30, 0.85, 0.48, 1 } or P.gold, P.plumDark, P.plumDark)
      draw_hd_or_px(sel_id, rp_x + 43, rp_y + 43, 54, 1, sdisc and { 1, 1, 1 } or { 0.78, 0.82, 0.90 })
      love.graphics.setColor(P.ink); love.graphics.print(su.name, rp_x + 82, rp_y + 18)
      love.graphics.setColor(P.inkSoft); love.graphics.print(string.upper(su.role) .. "  ·  " .. string.upper(su.family), rp_x + 82, rp_y + 38)
      love.graphics.setColor(sdisc and { 0.14, 0.56, 0.28, 1 } or P.inkSoft); love.graphics.print(sdisc and "Discovered" or "Undiscovered", rp_x + 82, rp_y + 56)
      local stt = su.stats
      love.graphics.setColor(P.ink)
      love.graphics.print("HP " .. stt.maxHp .. "   ATK " .. stt.attack .. "   ARM " .. stt.armor, rp_x + 12, rp_y + 88)
      love.graphics.print("SPD " .. string.format("%.2f", stt.attackSpeed) .. "   RNG " .. string.format("%.1f", stt.range), rp_x + 12, rp_y + 106)
      love.graphics.setColor(P.crimson); love.graphics.print(su.ability.name, rp_x + 12, rp_y + 132)
      love.graphics.setColor(P.inkSoft); love.graphics.printf(su.ability.desc, rp_x + 12, rp_y + 150, rp_w - 24, "left")
      love.graphics.setColor(P.ink); love.graphics.print("Evolutions:", rp_x + 12, rp_y + 196)
      for ei, eid in ipairs(su.evolutions or {}) do
        local ev = content.EVOLUTIONS[eid]
        if ev then
          love.graphics.setColor(P.inkSoft); love.graphics.print("- " .. ev.name .. " (" .. ev.branch .. ")", rp_x + 12, rp_y + 214 + (ei - 1) * 16)
        end
      end
    elseif ctx.codexTab == "enemies" then
      local classic_e = { "swarmer", "shieldbearer", "archer", "assassin", "healer", "summoner", "disruptor", "mimic" }
      local new_e = { "goblin_raider", "bone_crossbow", "dusk_stalker", "plague_mender", "void_caller", "hex_acolyte", "chest_mimic", "magma_brute" }
      local v_page = (ctx.villainPage == 2) and 2 or 1
      local e_list = (v_page == 2) and new_e or classic_e
      local sel_id = (ctx.codexSel and content.ENEMIES[ctx.codexSel]) and ctx.codexSel or e_list[1]
      ctx.codexSel = sel_id
      for i, eid in ipairs(e_list) do
        local en = content.ENEMIES[eid]
        local col_i, row_i = (i - 1) % 4, math.floor((i - 1) / 4)
        local gx, gy = lp_x + 12 + col_i * 82, lp_y + 14 + row_i * 116
        local active = (eid == sel_id)
        local bcol = active and P.gold or (en.isNew and P.sky or P.crimson)
        ui_w.rect_bevel(gx, gy, 76, 108, active and { 1.0, 0.94, 0.68, 1 } or { 0.14, 0.16, 0.24, 1 }, bcol, P.plumDark, bcol)
        draw_hd_or_px(eid, gx + 38, gy + 46, 56, 1, en.isNew and { 1, 1, 1 } or hd.get_enemy_tint(eid))
        if en.isNew then
          love.graphics.setColor(0.14, 0.56, 0.78, 0.92); love.graphics.rectangle("fill", gx + 42, gy + 3, 31, 11)
          love.graphics.setColor(1, 1, 1); love.graphics.printf("NEW", gx + 42, gy + 2, 31, "center")
        end
        love.graphics.setColor(active and P.ink or { 0.96, 0.92, 0.84, 1 })
        local short_e = en.name:match("([^ ]+)$") or en.name
        love.graphics.printf(short_e:sub(1, 10), gx + 2, gy + 84, 72, "center")
        local pick = eid
        ui_w.hitbox(ctx.ui, "cxe_" .. eid, gx, gy, 76, 108, function() ctx.codexSel = pick; audio.play("click") end)
      end
      local se = content.ENEMIES[sel_id]
      ui_w.rect_bevel(rp_x + 12, rp_y + 12, 68, 68, { 0.10, 0.10, 0.16, 1 }, se.isNew and P.sky or P.crimson, P.plumDark, P.plumDark)
      draw_hd_or_px(sel_id, rp_x + 46, rp_y + 46, 60, 1, se.isNew and { 1, 1, 1 } or hd.get_enemy_tint(sel_id))
      love.graphics.setColor(P.ink); love.graphics.printf(se.name, rp_x + 86, rp_y + 18, rp_w - 96, "left")
      love.graphics.setColor(se.isNew and P.sky or P.inkSoft); love.graphics.printf(string.upper(se.archetype or "enemy") .. (se.isNew and " · NEW (-59%)" or " · CLASSIC"), rp_x + 86, rp_y + 40, rp_w - 96, "left")
      local est = se.stats
      love.graphics.setColor(P.crimson)
      love.graphics.print("HP " .. est.maxHp .. "  ·  ATK " .. est.attack, rp_x + 12, rp_y + 96)
      love.graphics.setColor(P.ink)
      love.graphics.print("ARM " .. est.armor .. "   RES " .. est.resistance .. "   RNG " .. string.format("%.1f", est.range), rp_x + 12, rp_y + 118)
      love.graphics.print("SPD " .. string.format("%.2f", est.attackSpeed) .. "   MOV " .. string.format("%.2f", est.moveSpeed), rp_x + 12, rp_y + 138)
      love.graphics.setColor(P.inkSoft)
      love.graphics.printf(se.isNew and "New villain variant with 59% reduced power. Spawns alongside classic villains." or "Classic villain archetype spawning across Campaign, Endless & Arena maps.", rp_x + 12, rp_y + 168, rp_w - 24, "left")
      ui_w.button(ctx.ui, "vp_1", mx + 24, my + mh - 44, 128, 28, "Classic (8)", { active = v_page == 1, style = "parch", onClick = function() ctx.villainPage = 1; ctx.codexSel = classic_e[1]; audio.play("click") end })
      ui_w.button(ctx.ui, "vp_2", mx + 160, my + mh - 44, 128, 28, "New (8 · -59%)", { active = v_page == 2, style = "sky", onClick = function() ctx.villainPage = 2; ctx.codexSel = new_e[1]; audio.play("click") end })
    elseif ctx.codexTab == "bosses" then
      local sel_id = (ctx.codexSel and content.BOSSES[ctx.codexSel]) and ctx.codexSel or b_list[1]
      ctx.codexSel = sel_id
      for i, bid in ipairs(b_list) do
        local b = content.BOSSES[bid]
        local disc = has(disc_b, bid)
        local col_i, row_i = (i - 1) % 3, math.floor((i - 1) / 3)
        local gx, gy = lp_x + 14 + col_i * 108, lp_y + 14 + row_i * 116
        local active = (bid == sel_id)
        ui_w.rect_bevel(gx, gy, 100, 108, active and { 1.0, 0.94, 0.68, 1 } or { 0.14, 0.16, 0.24, 1 }, active and P.gold or (disc and { 0.30, 0.85, 0.48, 1 } or P.crimson), P.plumDark, active and P.gold or P.plumDark)
        draw_hd_or_px(bid, gx + 50, gy + 44, 62, 1, disc and { 1, 1, 1 } or { 0.82, 0.82, 0.88 })
        love.graphics.setColor(active and P.ink or { 0.96, 0.92, 0.84, 1 })
        love.graphics.printf(b.name:gsub("^THE ", ""):sub(1, 12), gx + 2, gy + 84, 96, "center")
        local pick = bid
        ui_w.hitbox(ctx.ui, "cxb_" .. bid, gx, gy, 100, 108, function() ctx.codexSel = pick; audio.play("click") end)
      end
      local sb = content.BOSSES[sel_id]
      ui_w.rect_bevel(rp_x + 12, rp_y + 12, 68, 68, { 0.10, 0.10, 0.16, 1 }, P.crimson, P.plumDark, P.plumDark)
      draw_hd_or_px(sel_id, rp_x + 46, rp_y + 46, 60, 1, { 1, 1, 1 })
      love.graphics.setColor(P.ink); love.graphics.printf(sb.name, rp_x + 86, rp_y + 18, rp_w - 96, "left")
      love.graphics.setColor(P.inkSoft); love.graphics.printf(sb.title or "Boss", rp_x + 86, rp_y + 44, rp_w - 96, "left")
      love.graphics.setColor(P.crimson); love.graphics.print("HP " .. sb.stats.maxHp .. "  ·  ATK " .. sb.stats.attack, rp_x + 12, rp_y + 96)
      love.graphics.setColor(P.inkSoft); love.graphics.printf(sb.desc or "", rp_x + 12, rp_y + 124, rp_w - 24, "left")
    elseif ctx.codexTab == "cores" then
      local idx = 0
      for _, c in pairs(items.CORES) do
        local rx, ry = lp_x + 10, lp_y + 10 + idx * 24
        if ry < lp_y + lp_h - 18 then
          love.graphics.setColor(c.color); love.graphics.rectangle("fill", rx, ry + 3, 10, 10)
          love.graphics.setColor(P.ink); love.graphics.print(c.name, rx + 16, ry)
        end
        idx = idx + 1
      end
      love.graphics.setColor(P.ink); love.graphics.print("Relics, Gear & Items:", rp_x + 12, rp_y + 10)
      local ri = 0
      for _, r in pairs(items.RELICS) do
        local ry = rp_y + 30 + ri * 18
        if ry < rp_y + rp_h - 68 then love.graphics.setColor(P.inkSoft); love.graphics.print("- " .. r.name, rp_x + 12, ry) end
        ri = ri + 1
      end
      ui_w.rect_bevel(rp_x + 10, rp_y + rp_h - 60, rp_w - 20, 52, { 0.85, 0.96, 0.87, 1 }, P.jade, P.plumDark, P.jade)
      love.graphics.setColor(P.ink); love.graphics.print("Health Bandage  [+]", rp_x + 18, rp_y + rp_h - 54)
      love.graphics.setColor(P.inkSoft)
      local bs = (ctx.state and ctx.state.economy and ctx.state.economy.bandages) or 0
      love.graphics.print("Stock:" .. bs .. "  Col:" .. (ctx.meta.bandagesCollected or 0) .. "  Rev:" .. (ctx.meta.bandagesRevived or 0), rp_x + 18, rp_y + rp_h - 36)
      love.graphics.print("Revives fallen ally at 60% HP!", rp_x + 18, rp_y + rp_h - 22)
    elseif ctx.codexTab == "synergies" then
      local per_page = 6
      local max_page = math.max(1, math.ceil(#meta_data.SYNERGIES / per_page))
      local pg = math.min(max_page, math.max(1, ctx.synPage or 1))
      local start_i = (pg - 1) * per_page + 1
      local end_i = math.min(#meta_data.SYNERGIES, start_i + per_page - 1)
      local slot = 0
      for i = start_i, end_i do
        local s = meta_data.SYNERGIES[i]
        local ry = lp_y + 12 + slot * 38
        love.graphics.setColor(P.ink); love.graphics.print(s.name, lp_x + 12, ry)
        love.graphics.setColor(P.inkSoft); love.graphics.printf(s.tags, lp_x + 12, ry + 15, lp_w - 24, "left")
        slot = slot + 1
      end
      love.graphics.setColor(P.ink); love.graphics.print("Synergy Guide", rp_x + 12, rp_y + 14)
      love.graphics.setColor(P.inkSoft); love.graphics.printf("Combine matching Cores, Traits, Relics & Heroes to unleash unstoppable combo builds.", rp_x + 12, rp_y + 42, rp_w - 24, "left")
      ui_w.button(ctx.ui, "syn_prev", mx + 24, my + mh - 44, 86, 28, "< Prev", { style = "parch", disabled = pg <= 1, onClick = function() ctx.synPage = pg - 1 end })
      love.graphics.setColor(P.ink); love.graphics.printf("Page " .. pg .. "/" .. max_page, mx + 114, my + mh - 36, 90, "center")
      ui_w.button(ctx.ui, "syn_next", mx + 208, my + mh - 44, 86, 28, "Next >", { style = "parch", disabled = pg >= max_page, onClick = function() ctx.synPage = pg + 1 end })
    else
      for i = 1, math.min(5, #meta_data.ACHIEVEMENTS) do
        local a = meta_data.ACHIEVEMENTS[i]
        local own = has(ctx.meta.achievements, a.id)
        local ry = lp_y + 12 + (i - 1) * 46
        love.graphics.setColor(own and P.jade or P.inkSoft); love.graphics.print((own and "[*] " or "[ ] ") .. a.name, lp_x + 12, ry)
        love.graphics.setColor(P.inkSoft); love.graphics.print(a.desc, lp_x + 12, ry + 16)
      end
      for i = 6, #meta_data.ACHIEVEMENTS do
        local a = meta_data.ACHIEVEMENTS[i]
        local own = has(ctx.meta.achievements, a.id)
        local ry = rp_y + 12 + (i - 6) * 46
        love.graphics.setColor(own and P.jade or P.inkSoft); love.graphics.print((own and "[*] " or "[ ] ") .. a.name, rp_x + 12, ry)
        love.graphics.setColor(P.inkSoft); love.graphics.printf(a.desc, rp_x + 12, ry + 16, rp_w - 24, "left")
      end
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Close", { style = "gold", onClick = function()
      if m.returnToMap and ctx.state and ctx.state.arenaMap then
        ctx.selMapNodeId = ctx.state.arenaMap.available[1] or ctx.state.arenaMap.currentNodeId
        ctx.modal = { type = "world_map" }
      else
        ctx.modal = nil
      end
    end })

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
      local rep_list = ctx.state.lastReport or {}
      for i = 1, math.min(8, #rep_list) do
        local r = rep_list[i]
        local ry = my + 74 + (i - 1) * 32
        love.graphics.setColor(P.ink); love.graphics.print(r.name, mx + 34, ry + 4)
        love.graphics.setColor(P.parchShade); love.graphics.rectangle("fill", mx + 180, ry + 4, 340, 16)
        love.graphics.setColor(P.crimson); love.graphics.rectangle("fill", mx + 180, ry + 4, 340 * (r.damage / max_d), 16)
        love.graphics.setColor(P.ink); love.graphics.print(tostring(r.damage), mx + 530, ry + 4)
      end
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Close", { style = "gold", onClick = function()
      if m.returnToMap and ctx.state and ctx.state.arenaMap then
        ctx.selMapNodeId = ctx.state.arenaMap.available[1] or ctx.state.arenaMap.currentNodeId
        ctx.modal = { type = "world_map" }
      else
        ctx.modal = nil
      end
    end })

  elseif m.type == "meta_tree" then
    reconcile_embers()
    ctx.meta.unlocks = ctx.meta.unlocks or {}
    -- 1000X Enhanced Constellation Skill Tree!
    ui_w.rect_bevel(mx, my, mw, mh, { 0.045, 0.065, 0.125, 0.99 }, { 0.86, 0.67, 0.28, 1 }, P.plumDark, { 0.96, 0.81, 0.37, 1 })
    local unlocked = ctx.meta.unlocks or {}
    local by_id = {}
    for _, u in ipairs(meta_data.META_UPGRADES) do by_id[u.id] = u end
    local sel_id = (ctx.selMetaNode and by_id[ctx.selMetaNode]) and ctx.selMetaNode or meta_data.META_UPGRADES[1].id
    ctx.selMetaNode = sel_id
    local cur = by_id[sel_id]
    local bcol = { economy = { 0.98, 0.80, 0.08 }, combat = { 0.98, 0.44, 0.52 }, tactics = { 0.22, 0.74, 0.97 } }

    -- Ornate Header + Ember Pill + Branch Chips
    local prev_f = love.graphics.getFont and love.graphics.getFont() or nil
    local hf = hd.get_heading_font()
    if hf and love.graphics.setFont then love.graphics.setFont(hf) end
    love.graphics.setColor(1.0, 0.92, 0.62)
    love.graphics.print("CONSTELLATION SKILL TREE", mx + 18, my + 10)
    if prev_f and love.graphics.setFont then love.graphics.setFont(prev_f) end
    love.graphics.setColor(0.62, 0.70, 0.82)
    love.graphics.print(#unlocked .. "/" .. #meta_data.META_UPGRADES .. " UNLOCKED", mx + 290, my + 16)
    -- Glowing Ember Pill
    ui_w.rect_bevel(mx + mw - 144, my + 10, 126, 24, { 0.08, 0.14, 0.26, 1 }, { 0.22, 0.74, 0.97, 1 }, P.plumDark, { 0.49, 0.83, 0.99, 1 })
    hd.draw_ember_gem(mx + mw - 130, my + 22, 6, ctx.bv.time)
    love.graphics.setColor(0.75, 0.92, 1.0)
    love.graphics.printf(tostring(ctx.meta.embers or 0) .. " Embers", mx + mw - 118, my + 16, 94, "center")
    -- Branch Pills
    local br_pills = { { "ECONOMY", bcol.economy, mx + 18 }, { "COMBAT", bcol.combat, mx + 104 }, { "TACTICS", bcol.tactics, mx + 186 } }
    for _, bp in ipairs(br_pills) do
      love.graphics.setColor(bp[2][1], bp[2][2], bp[2][3], 0.18)
      love.graphics.rectangle("fill", bp[3], my + 37, 78, 16, 7, 7)
      love.graphics.setColor(bp[2][1], bp[2][2], bp[2][3], 0.88)
      love.graphics.setLineWidth(1)
      love.graphics.rectangle("line", bp[3], my + 37, 78, 16, 7, 7)
      love.graphics.printf(bp[1], bp[3], my + 39, 78, "center")
    end

    -- Left Cosmic Constellation Graph Canvas
    local cx0, cy0, cw0, ch0 = mx + 18, my + 58, 396, 268
    ui_w.rect_bevel(cx0, cy0, cw0, ch0, { 0.028, 0.042, 0.086, 1 }, { 0.34, 0.44, 0.62, 0.7 }, P.plumDark, { 0.76, 0.60, 0.26, 0.65 })
    -- Soft branch nebula washes
    love.graphics.setBlendMode("add")
    love.graphics.setColor(0.98, 0.80, 0.08, 0.06); love.graphics.ellipse("fill", cx0 + cw0 * 0.56, cy0 + ch0 * 0.19, cw0 * 0.40, 32)
    love.graphics.setColor(0.98, 0.44, 0.52, 0.06); love.graphics.ellipse("fill", cx0 + cw0 * 0.56, cy0 + ch0 * 0.50, cw0 * 0.40, 32)
    love.graphics.setColor(0.22, 0.74, 0.97, 0.06); love.graphics.ellipse("fill", cx0 + cw0 * 0.56, cy0 + ch0 * 0.81, cw0 * 0.40, 32)
    -- Subtle twinkling constellation stars
    for si = 1, 22 do
      local sx = cx0 + ((si * 67 + 19) % (cw0 - 16)) + 8
      local sy = cy0 + ((si * 43 + 11) % (ch0 - 16)) + 8
      local sa = 0.22 + 0.28 * math.sin((ctx.bv.time or 0) * 2.1 + si * 1.4)
      love.graphics.setColor(0.85, 0.92, 1.0, sa)
      love.graphics.circle("fill", sx, sy, (si % 3 == 0) and 1.3 or 0.85)
    end
    -- Glowing double-pass energy conduit lines
    for _, u in ipairs(meta_data.META_UPGRADES) do
      if u.req and by_id[u.req] then
        local p = by_id[u.req]
        local x1, y1 = cx0 + (p.x / 100) * cw0, cy0 + (p.y / 100) * ch0
        local x2, y2 = cx0 + (u.x / 100) * cw0, cy0 + (u.y / 100) * ch0
        local learned = has(unlocked, u.id)
        local avail = has(unlocked, p.id)
        local lc = learned and { 0.29, 0.87, 0.50 } or (avail and bcol[u.branch] or { 0.34, 0.42, 0.56 })
        local mx_seg = (x1 + x2) / 2
        love.graphics.setColor(lc[1], lc[2], lc[3], learned and 0.26 or avail and 0.22 or 0.10)
        love.graphics.setLineWidth(7)
        love.graphics.line(x1, y1, mx_seg, y1, mx_seg, y2, x2, y2)
        love.graphics.setColor(lc[1], lc[2], lc[3], learned and 0.95 or avail and 0.85 or 0.38)
        love.graphics.setLineWidth(learned and 2.6 or 1.9)
        love.graphics.line(x1, y1, mx_seg, y1, mx_seg, y2, x2, y2)
      end
    end
    love.graphics.setBlendMode("alpha")

    local function draw_sk_icon(id, nx, ny, col)
      love.graphics.setColor(col[1], col[2], col[3], 1)
      if id == "start_gold" or id == "lucky_dividend" then
        love.graphics.circle("fill", nx, ny, 7.5)
        love.graphics.setColor(0.06, 0.08, 0.14, 1); love.graphics.setLineWidth(1.5); love.graphics.circle("line", nx, ny, 4.2)
      elseif id == "start_essence" then
        love.graphics.polygon("fill", nx, ny - 8, nx + 7, ny, nx, ny + 8, nx - 7, ny)
        love.graphics.setColor(1, 1, 1, 0.55); love.graphics.polygon("fill", nx, ny - 5, nx + 3, ny, nx, ny + 2, nx - 3, ny)
      elseif id == "shop_slot" or id == "shop_discount" then
        love.graphics.rectangle("fill", nx - 6, ny - 6, 12, 12, 2, 2)
        love.graphics.setColor(0.06, 0.08, 0.14, 1); love.graphics.setLineWidth(1.6)
        love.graphics.line(nx - 4, ny - 2, nx + 4, ny - 2); love.graphics.line(nx - 4, ny + 2, nx + 4, ny + 2)
      elseif id == "combat_might" or id == "combat_crit" then
        love.graphics.setLineWidth(2.6); love.graphics.line(nx - 6, ny + 6, nx + 6, ny - 6)
        love.graphics.line(nx - 3, ny + 1, nx + 2, ny + 6)
        love.graphics.circle("fill", nx - 6, ny + 6, 2)
      elseif id == "combat_iron" or id == "tactics_cap" then
        love.graphics.polygon("fill", nx - 6.5, ny - 6, nx + 6.5, ny - 6, nx + 6.5, ny + 1, nx, ny + 8, nx - 6.5, ny + 1)
      elseif id == "combat_surge" then
        love.graphics.polygon("fill", nx + 2, ny - 8, nx - 5, ny + 1, nx + 1, ny + 1, nx - 2, ny + 8, nx + 6, ny - 1, nx, ny - 1)
      elseif id == "start_nudge" then
        love.graphics.setLineWidth(2.2); love.graphics.circle("line", nx, ny, 6)
        love.graphics.polygon("fill", nx + 5, ny - 4, nx + 9, ny + 1, nx + 2, ny + 1)
      else
        love.graphics.setLineWidth(2.2)
        love.graphics.line(nx, ny - 7, nx, ny + 7); love.graphics.line(nx - 7, ny, nx + 7, ny)
        love.graphics.line(nx - 5, ny - 5, nx + 5, ny + 5); love.graphics.line(nx + 5, ny - 5, nx - 5, ny + 5)
      end
      love.graphics.setLineWidth(1.5)
    end

    for _, u in ipairs(meta_data.META_UPGRADES) do
      local own = has(unlocked, u.id)
      local ok_req = (not u.req) or has(unlocked, u.req)
      local is_sel = (u.id == sel_id)
      local nx = cx0 + (u.x / 100) * cw0
      local ny = cy0 + (u.y / 100) * ch0
      local ring = own and { 0.29, 0.87, 0.50, 1 } or (ok_req and bcol[u.branch] or { 0.34, 0.42, 0.54, 1 })
      if is_sel or (ok_req and not own) then
        local pa = is_sel and 0.34 or (0.14 + 0.08 * math.sin((ctx.bv.time or 0) * 4))
        love.graphics.setBlendMode("add")
        love.graphics.setColor(ring[1], ring[2], ring[3], pa)
        love.graphics.circle("fill", nx, ny, is_sel and 25 or 21)
        love.graphics.setBlendMode("alpha")
      end
      if is_sel then
        love.graphics.setColor(1.0, 0.94, 0.58, 0.98)
        love.graphics.setLineWidth(2.2)
        love.graphics.circle("line", nx, ny, 21)
      end
      love.graphics.setColor(own and { 0.08, 0.30, 0.19, 1 } or ok_req and { 0.11, 0.17, 0.29, 1 } or { 0.07, 0.10, 0.16, 1 })
      love.graphics.circle("fill", nx, ny, 16)
      love.graphics.setColor(ring); love.graphics.setLineWidth(is_sel and 2.5 or 2); love.graphics.circle("line", nx, ny, 16)
      love.graphics.setColor(1, 1, 1, 0.16); love.graphics.setLineWidth(1); love.graphics.circle("line", nx, ny, 12.5)
      draw_sk_icon(u.id, nx, ny, own and { 0.65, 0.98, 0.76 } or ring)
      -- Clean pill tag underneath (ZERO overlap with node circle or adjacent tags!)
      local tag_txt = (u.short or u.name:match("%S+")) .. " " .. (own and "ON" or tostring(u.cost))
      local tw = 58
      love.graphics.setColor(0.03, 0.05, 0.10, 0.92)
      love.graphics.rectangle("fill", nx - tw / 2, ny + 18, tw, 13, 3, 3)
      love.graphics.setColor(own and { 0.29, 0.87, 0.50, 0.65 } or { 0.45, 0.55, 0.72, 0.42 })
      love.graphics.setLineWidth(1)
      love.graphics.rectangle("line", nx - tw / 2, ny + 18, tw, 13, 3, 3)
      love.graphics.setColor(own and { 0.55, 0.96, 0.68, 1 } or (ok_req and { 0.99, 0.90, 0.52, 1 } or { 0.70, 0.76, 0.86, 0.95 }))
      love.graphics.printf(tag_txt, nx - tw / 2, ny + 18, tw, "center")
      local pick = u.id
      ui_w.hitbox(ctx.ui, "skn_" .. u.id, nx - 26, ny - 22, 52, 54, function() ctx.selMetaNode = pick; audio.play("click") end)
    end

    -- Right Elevated Hero Inspector Card
    local ix, iy, iw, ih = mx + 424, my + 58, 198, 268
    local ic = has(unlocked, cur.id) and { 0.29, 0.87, 0.50, 1 } or (bcol[cur.branch] or P.gold)
    ui_w.rect_bevel(ix, iy, iw, ih, { 0.075, 0.11, 0.20, 1 }, ic, P.plumDark, ic)
    local cur_own = has(unlocked, cur.id)
    local cur_req = (not cur.req) or has(unlocked, cur.req)
    -- Glowing Preview Medallion inside Inspector
    love.graphics.setBlendMode("add"); love.graphics.setColor(ic[1], ic[2], ic[3], 0.20); love.graphics.circle("fill", ix + 30, iy + 32, 22); love.graphics.setBlendMode("alpha")
    love.graphics.setColor(0.08, 0.12, 0.22, 1); love.graphics.circle("fill", ix + 30, iy + 32, 18)
    love.graphics.setColor(ic); love.graphics.setLineWidth(2); love.graphics.circle("line", ix + 30, iy + 32, 18)
    draw_sk_icon(cur.id, ix + 30, iy + 32, ic)
    love.graphics.setColor(bcol[cur.branch]); love.graphics.print(string.upper(cur.branch), ix + 56, iy + 14)
    love.graphics.setColor(1.0, 0.96, 0.82); love.graphics.printf(cur.name, ix + 56, iy + 30, iw - 66, "left")
    love.graphics.setColor(1, 1, 1, 0.12); love.graphics.rectangle("fill", ix + 12, iy + 58, iw - 24, 1)
    love.graphics.setColor(cur_own and { 0.29, 0.87, 0.50 } or cur_req and P.goldLight or P.textDim)
    love.graphics.print(cur_own and "LEARNED & ACTIVE" or cur_req and "AVAILABLE TO UNLOCK" or ("REQ: " .. (by_id[cur.req] and by_id[cur.req].name or "")), ix + 12, iy + 66)
    love.graphics.setColor(0.88, 0.92, 0.97)
    love.graphics.printf(cur.desc or "", ix + 12, iy + 90, iw - 24, "left")
    -- Bonus Pill
    ui_w.rect_bevel(ix + 12, iy + 144, iw - 24, 24, { 0.08, 0.26, 0.17, 1 }, { 0.29, 0.87, 0.50, 1 }, P.plumDark, { 0.29, 0.87, 0.50, 1 })
    love.graphics.setColor(0.75, 0.98, 0.82); love.graphics.printf(cur.bonus or "+Perk", ix + 12, iy + 149, iw - 24, "center")
    -- Cost Row
    ui_w.rect_bevel(ix + 12, iy + 180, iw - 24, 28, { 0.04, 0.07, 0.14, 1 }, { 0.34, 0.44, 0.62, 0.7 }, P.plumDark, P.plumDark)
    love.graphics.setColor(0.74, 0.80, 0.90); love.graphics.print("Cost", ix + 20, iy + 187)
    love.graphics.setColor(P.goldLight); love.graphics.printf(tostring(cur.cost) .. " Emb", ix + 12, iy + 187, iw - 32, "right")
    ui_w.button(ctx.ui, "sk_buy", ix + 12, iy + ih - 44, iw - 24, 34, cur_own and "ACTIVE" or (not cur_req and "LOCKED" or ("UNLOCK · " .. cur.cost .. " Emb")), {
      style = cur_own and "parch" or (cur_req and (ctx.meta.embers or 0) >= cur.cost and "gold" or "plum"),
      onClick = function()
        ctx.meta.unlocks = ctx.meta.unlocks or {}
        if has(ctx.meta.unlocks, cur.id) then notify(cur.name .. " is already active!"); return end
        if not cur_req then notify("Unlock " .. (by_id[cur.req] and by_id[cur.req].name or "previous perk") .. " first!"); audio.play("click"); return end
        local cur_e = math.max(0, math.floor(tonumber(ctx.meta.embers) or 0))
        if cur_e < cur.cost then notify("Need " .. cur.cost .. " Embers (have " .. cur_e .. ")."); audio.play("click"); return end
        ctx.meta.embers = math.max(0, cur_e - cur.cost)
        if ctx.account then ctx.account.embers = ctx.meta.embers; accounts.save(ctx.account) end
        ctx.meta.unlocks[#ctx.meta.unlocks + 1] = cur.id
        if ctx.state then
          if cur.id == "tactics_cap" then ctx.state.armyCap = math.min(9, ctx.state.armyCap + 1)
          elseif cur.id == "start_gold" then ctx.state.economy.gold = ctx.state.economy.gold + 22
          elseif cur.id == "start_essence" then ctx.state.economy.essence = (ctx.state.economy.essence or 0) + 2
          elseif cur.id == "start_nudge" then ctx.state.economy.nudges = (ctx.state.economy.nudges or 0) + 1; ctx.state.economy.rotates = (ctx.state.economy.rotates or 0) + 1
          elseif cur.id == "unlock_frost" or cur.id == "stage_frostveil" then ctx.state.economy.wildTokens = (ctx.state.economy.wildTokens or 0) + 1
          elseif cur.id == "shop_discount" and ctx.state.shopState and ctx.state.shopState.offers then
            for _, o in ipairs(ctx.state.shopState.offers) do
              if not o.bought then o.cost = math.max(15, math.floor(o.cost * 0.85 + 0.5)) end
            end
            if ctx.state.shopState.contract and not ctx.state.shopState.contract.accepted then
              ctx.state.shopState.contract.cost = math.max(28, math.floor(ctx.state.shopState.contract.cost * 0.85 + 0.5))
            end
          elseif cur.id == "shop_slot" and ctx.state.shopState and ctx.state.shopState.offers and #ctx.state.shopState.offers < 4 then
            local rsvc = rng_mod.RngService.restore(ctx.state.rngSnap)
            local ref = rewards.generate_shop_offers(ctx.state, rsvc:stream("rewards"), { extraSlot = true, discountMult = has(ctx.meta.unlocks, "shop_discount") and 0.85 or 1.0 })
            ctx.state.rngSnap = rsvc:snapshot()
            for _, cand in ipairs(ref.offers) do
              local dup = false
              for _, ex in ipairs(ctx.state.shopState.offers) do if ex.id == cand.id then dup = true; break end end
              if not dup then ctx.state.shopState.offers[#ctx.state.shopState.offers + 1] = cand; break end
            end
          end
          if ctx.combatSim and not ctx.combatSim.done then
            if cur.id == "combat_might" then
              for _, a in ipairs(ctx.combatSim.allies) do if a.alive then a.attack = math.floor(a.attack * 1.15); a.magicPower = math.floor(a.magicPower * 1.15) end end
            elseif cur.id == "combat_iron" then
              for _, a in ipairs(ctx.combatSim.allies) do if a.alive then a.maxHp = math.floor(a.maxHp * 1.15); a.hp = math.floor(a.hp * 1.15); a.armor = a.armor + 10 end end
            elseif cur.id == "combat_crit" then
              for _, a in ipairs(ctx.combatSim.allies) do if a.alive then a.critChance = math.min(0.90, a.critChance + 0.10); a.critDamage = a.critDamage + 0.25 end end
            elseif cur.id == "combat_surge" then
              ctx.combatSim.surge = math.max(ctx.combatSim.surge or 0, 50)
              ctx.combatSim.surgeMult = 1.3
              for _, a in ipairs(ctx.combatSim.allies) do if a.alive then a.energyGain = (a.energyGain or 0) + 0.30; a.energy = math.min(a.energyMax, a.energy + math.floor(a.energyMax * 0.5)) end end
            end
          end
          save.save_run(ctx.state.saveSlot, ctx.state)
        end
        save.save_meta(ctx.meta); sync_cloud_now(); audio.play("evolve"); notify("Unlocked " .. cur.name .. "!")
      end,
    })

    -- Bottom Legend & Close bar
    love.graphics.setColor(0.45, 0.50, 0.60); love.graphics.print("[ ] Locked", mx + 22, my + mh - 36)
    love.graphics.setColor(P.goldLight);       love.graphics.print("[*] Available", mx + 108, my + mh - 36)
    love.graphics.setColor(0.29, 0.87, 0.50);  love.graphics.print("[+] Learned  ·  Active: " .. #unlocked, mx + 214, my + mh - 36)
    ui_w.button(ctx.ui, "m_close", mx + mw - 116, my + mh - 42, 98, 28, "Close", { style = "parch", onClick = function() ctx.modal = nil end })

  elseif m.type == "treasury" then
    local eco = ctx.state and ctx.state.economy or { gems = 0, coins = 0 }
    local fnt_tr = love.graphics.getFont and love.graphics.getFont() or nil
    local function text_w(s)
      local ok_w, w = pcall(function() return fnt_tr and fnt_tr:getWidth(s) or (#tostring(s) * 6.8) end)
      return ok_w and w or (#tostring(s) * 6.8)
    end
    local function print_with_icon(txt, x, y, icon_fn, r)
      love.graphics.print(txt, x, y)
      local ix = x + text_w(txt) + (r or 6) + 5
      icon_fn(ix, y + 7, r or 6, ctx.bv.time)
      return ix + (r or 6) + 5
    end
    local function draw_treasury_btn(id, bx_t, by_t, bw_t, bh_t, style, line1, line2, icon_fn, fn)
      ui_w.button(ctx.ui, id, bx_t, by_t, bw_t, bh_t, "", { style = style, onClick = fn })
      local tw1 = text_w(line1) + 18
      local tx1 = bx_t + (bw_t - tw1) / 2
      love.graphics.setColor((style == "parch") and P.ink or { 1, 0.98, 0.90, 1 })
      if line2 then
        local y1 = (bh_t >= 54) and (by_t + 11) or (by_t + 8)
        local y2 = (bh_t >= 54) and (by_t + 33) or (by_t + 28)
        print_with_icon(line1, tx1, y1, icon_fn, 6)
        love.graphics.setColor((style == "parch") and P.inkSoft or { 0.95, 0.93, 0.85, 0.92 })
        love.graphics.printf(line2, bx_t + 6, y2, bw_t - 12, "center")
      else
        print_with_icon(line1, tx1, by_t + math.floor((bh_t - 14) / 2), icon_fn, 6)
      end
    end
    -- Centered header with crisp Gem & Coin icons right after each value
    local hdr_a = "FORGE TREASURY  ·  GEMS " .. tostring(eco.gems or 0)
    local hdr_b = "  ·  COINS " .. tostring(eco.coins or 0)
    local hdr_tw = text_w(hdr_a) + 18 + text_w(hdr_b) + 18
    local hx0 = mx + (mw - hdr_tw) / 2
    love.graphics.setColor(P.plumDark); love.graphics.rectangle("fill", mx + 24, my + 8, mw - 48, 26, 4, 4)
    love.graphics.setColor(P.goldLight)
    local hx1 = print_with_icon(hdr_a, hx0, my + 14, hd.draw_astral_gem, 6)
    love.graphics.setColor(P.goldLight)
    print_with_icon(hdr_b, hx1, my + 14, hd.draw_valor_coin, 6)

    love.graphics.setColor(0.22, 0.78, 0.98)
    local g_end = print_with_icon("ASTRAL GEMS (" .. tostring(eco.gems or 0) .. ")", mx + 24, my + 48, hd.draw_astral_gem, 6)
    love.graphics.setColor(0.56, 0.84, 0.98)
    love.graphics.print("  —  Bosses, Jackpots & Milestones", g_end + 2, my + 48)
    draw_treasury_btn("tr_evo", mx + 24, my + 74, 290, 58, "sky", "EVO BOOST · 3 Gems", "Unlock Evolution on 1 hero", hd.draw_astral_gem, function()
      local r = run_mgr.exchange_gems(ctx.state, ctx.meta, "evo_boost")
      if r.ok then audio.play("evolve"); ctx.stateSavedAt = os.time(); save.save_run(ctx.state.saveSlot, ctx.state); sync_cloud_now() end; notify(r.msg or r.reason)
    end)
    draw_treasury_btn("tr_vlt", mx + 326, my + 74, 290, 58, "gold", "VAULT CHEST · 5 Gems", "Random Core or +90 Gold", hd.draw_astral_gem, function()
      local r = run_mgr.exchange_gems(ctx.state, ctx.meta, "vault_chest")
      if r.ok then audio.play("chest"); ctx.stateSavedAt = os.time(); save.save_run(ctx.state.saveSlot, ctx.state); sync_cloud_now() end; notify(r.msg or r.reason)
    end)
    love.graphics.setColor(0.96, 0.72, 0.30)
    local c_end = print_with_icon("VALOR COINS (" .. tostring(eco.coins or 0) .. ")", mx + 24, my + 160, hd.draw_valor_coin, 6)
    love.graphics.setColor(0.94, 0.80, 0.48)
    love.graphics.print("  —  Match-3 & Wave Clears", c_end + 2, my + 160)
    draw_treasury_btn("tr_hl", mx + 24, my + 184, 290, 48, "parch", "SQUAD HEAL · 3 Coins", "100% HP to all allies", hd.draw_valor_coin, function()
      local r = run_mgr.exchange_coins(ctx.state, "heal_all")
      if r.ok then audio.play("heal"); ctx.stateSavedAt = os.time(); save.save_run(ctx.state.saveSlot, ctx.state); sync_cloud_now() end; notify(r.msg or r.reason)
    end)
    draw_treasury_btn("tr_bd", mx + 326, my + 184, 290, 48, "sky", "+2 BANDAGES · 2 Coins", "Revive or heal in battle", hd.draw_valor_coin, function()
      local r = run_mgr.exchange_coins(ctx.state, "bandage_pack")
      if r.ok then
        ctx.meta.bandagesCollected = (ctx.meta.bandagesCollected or 0) + 2
        ctx.meta.discoveredBandage = true
        ctx.stateSavedAt = os.time()
        save.save_meta(ctx.meta); audio.play("heal"); save.save_run(ctx.state.saveSlot, ctx.state); sync_cloud_now()
      end
      notify(r.msg or r.reason)
    end)
    draw_treasury_btn("tr_tn", mx + 24, my + 240, 290, 48, "crimson", "WAR TONIC · 4 Coins", "+24 HP / +6 ATK boost", hd.draw_valor_coin, function()
      local r = run_mgr.exchange_coins(ctx.state, "tonic")
      if r.ok then audio.play("evolve"); ctx.stateSavedAt = os.time(); save.save_run(ctx.state.saveSlot, ctx.state); sync_cloud_now() end; notify(r.msg or r.reason)
    end)
    draw_treasury_btn("tr_cp", mx + 326, my + 240, 290, 48, "gold", "BANNER · 8 Coins", "+1 Army Cap slot", hd.draw_valor_coin, function()
      local r = run_mgr.exchange_coins(ctx.state, "cap_banner")
      if r.ok then audio.play("jackpot"); ctx.stateSavedAt = os.time(); save.save_run(ctx.state.saveSlot, ctx.state); sync_cloud_now() end; notify(r.msg or r.reason)
    end)
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Done", { style = "gold", onClick = function() ctx.modal = nil end })

  elseif m.type == "update" then
    local info = m.info or { current = updater.CURRENT_VERSION, latest = updater.CURRENT_VERSION, url = updater.ITCH_GAME_URL }
    draw_modal_title("UPDATE AVAILABLE", mx, my + 12, mw)
    ui_w.rect_bevel(mx + 48, my + 62, mw - 96, 130, { 0.08, 0.12, 0.22, 0.96 }, P.gold, P.plumDark, P.gold)
    love.graphics.setColor(P.goldLight)
    love.graphics.printf("A newer version of LongLast is ready!", mx + 60, my + 84, mw - 120, "center")
    love.graphics.setColor(0.86, 0.91, 0.98)
    love.graphics.printf("Current: v" .. tostring(info.current) .. "   ->   Latest: v" .. tostring(info.latest), mx + 60, my + 118, mw - 120, "center")
    love.graphics.setColor(0.68, 0.78, 0.90)
    love.graphics.printf("Your saved progress stays intact when installing the update.", mx + 60, my + 150, mw - 120, "center")
    ui_w.button(ctx.ui, "upd_now", mx + 96, my + 240, 210, 42, "UPDATE NOW", { style = "gold", onClick = function()
      updater.open_download_page(info.url)
      audio.play("click")
      ctx.modal = nil
    end })
    ui_w.button(ctx.ui, "upd_lat", mx + mw - 306, my + 240, 210, 42, "LATER", { style = "parch", onClick = function()
      updater.dismiss(info.latest)
      audio.play("click")
      ctx.modal = nil
    end })

  elseif m.type == "settings" then
    local st = audio.get_state()
    draw_modal_title("SETTINGS", mx, my + 10, mw)
    ui_w.button(ctx.ui, "set_sfx", mx + 80, my + 56, 220, 42, "SFX: " .. (st.sfxEnabled and "ON" or "OFF"), { active = st.sfxEnabled, style = st.sfxEnabled and "gold" or "crimson", onClick = function() ctx.meta.settings.sfxEnabled = audio.toggle_sfx(); save.save_meta(ctx.meta); supabase.schedule_sync(build_cloud_snapshot); notify("SFX " .. (ctx.meta.settings.sfxEnabled and "ON" or "OFF"), 1.2) end })
    ui_w.button(ctx.ui, "set_mus", mx + 340, my + 56, 220, 42, "Music: " .. (st.musicEnabled and "ON" or "OFF"), { active = st.musicEnabled, style = st.musicEnabled and "gold" or "crimson", onClick = function() ctx.meta.settings.musicEnabled = audio.toggle_music(); save.save_meta(ctx.meta); supabase.schedule_sync(build_cloud_snapshot); notify("Music " .. (ctx.meta.settings.musicEnabled and "ON" or "OFF"), 1.2) end })
    ui_w.button(ctx.ui, "set_vd", mx + 80, my + 114, 140, 32, "Vol -", { style = "parch", onClick = function() audio.set_master(st.masterVol - 0.1); ctx.meta.settings.masterVol = audio.get_state().masterVol; save.save_meta(ctx.meta); supabase.schedule_sync(build_cloud_snapshot); audio.play("click") end })
    love.graphics.setColor(P.ink); love.graphics.printf("Master: " .. math.floor(st.masterVol * 100 + 0.5) .. "%", mx + 220, my + 123, 200, "center")
    ui_w.button(ctx.ui, "set_vu", mx + 420, my + 114, 140, 32, "Vol +", { style = "parch", onClick = function() audio.set_master(st.masterVol + 0.1); ctx.meta.settings.masterVol = audio.get_state().masterVol; save.save_meta(ctx.meta); supabase.schedule_sync(build_cloud_snapshot); audio.play("click") end })
    ui_w.button(ctx.ui, "set_shk", mx + 80, my + 166, 220, 30, "Shake: " .. (ctx.meta.settings.shakeEnabled ~= false and "ON" or "OFF"), { style = "parch", onClick = function() ctx.meta.settings.shakeEnabled = not ctx.meta.settings.shakeEnabled; save.save_meta(ctx.meta) end })
    ui_w.button(ctx.ui, "set_pop", mx + 340, my + 166, 220, 30, "Popups: " .. (ctx.meta.settings.showPopups ~= false and "ON" or "OFF"), { style = "parch", onClick = function() ctx.meta.settings.showPopups = (ctx.meta.settings.showPopups == false); save.save_meta(ctx.meta) end })
    ui_w.button(ctx.ui, "set_spd", mx + 80, my + 206, 480, 32, "Default Speed: " .. tostring(ctx.meta.settings.defaultSpeed or 1) .. "x", { style = "parch", onClick = function() local ns = ((ctx.meta.settings.defaultSpeed or 1) % 3) + 1; ctx.meta.settings.defaultSpeed = ns; ctx.speed = ns; save.save_meta(ctx.meta) end })
    ui_w.button(ctx.ui, "set_lg",  mx + 80, my + 248, 220, 32, "About / Legal / Report", { style = "sky", onClick = function() ctx.legalTab = "about"; ctx.modal = { type = "legal" } end })
    if ctx.confirmReset then
      ui_w.button(ctx.ui, "set_rst_y", mx + 340, my + 248, 146, 32, "CONFIRM RESET", { style = "crimson", onClick = function() save.clear_run(ctx.menuSlot); ctx.confirmReset = false; notify("Cleared Save Slot " .. ctx.menuSlot) end })
      ui_w.button(ctx.ui, "set_rst_n", mx + 492, my + 248, 68, 32, "No", { style = "parch", onClick = function() ctx.confirmReset = false end })
    else
      ui_w.button(ctx.ui, "set_rst", mx + 340, my + 248, 220, 32, "Clear Save Slot " .. ctx.menuSlot, { style = "crimson", onClick = function() ctx.confirmReset = true end })
    end
    if ctx.confirmExit then
      ui_w.button(ctx.ui, "set_ex_y", mx + 80, my + 292, 340, 34, "CONFIRM EXIT GAME", { style = "crimson", onClick = function()
        ctx.confirmExit = false
        ctx.confirmReset = false
        pcall(M.on_quit)
        pcall(sync_cloud_now)
        if type(love) == "table" and love.event and love.event.quit then
          pcall(love.event.quit, 0)
        end
      end })
      ui_w.button(ctx.ui, "set_ex_n", mx + 432, my + 292, 128, 34, "Cancel", { style = "parch", onClick = function() ctx.confirmExit = false; audio.play("click") end })
    else
      ui_w.button(ctx.ui, "set_exit", mx + 80, my + 292, 480, 34, "Exit Game", { style = "crimson", onClick = function() ctx.confirmExit = true; ctx.confirmReset = false; audio.play("click") end })
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Done", { style = "gold", onClick = function() ctx.confirmReset = false; ctx.confirmExit = false; ctx.modal = nil; ctx.paused = false end })

  elseif m.type == "pause" then
    love.graphics.printf("PAUSED", mx, my + 40, mw, "center")
    ui_w.button(ctx.ui, "p_res", mx + 210, my + 100, 220, 38, "RESUME", { style = "gold", onClick = function() ctx.modal = nil; ctx.paused = false end })
    ui_w.button(ctx.ui, "p_sav", mx + 210, my + 154, 220, 38, "SAVE & MENU", { style = "sky", onClick = function() save.save_run(ctx.state.saveSlot, ctx.state); ctx.modal = nil; ctx.paused = false; ctx.screen = "menu" end })
    ui_w.button(ctx.ui, "p_set", mx + 210, my + 208, 220, 38, "SETTINGS", { style = "parch", onClick = function() ctx.modal = { type = "settings" } end })
    ui_w.button(ctx.ui, "p_for", mx + 210, my + 262, 220, 38, "FORFEIT RUN", { style = "crimson", onClick = function() save.clear_run(ctx.state.saveSlot); ctx.state.result = "defeat"; ctx.state.resultReason = "Run forfeited."; ctx.modal = nil; ctx.paused = false; ctx.screen = "results" end })

  elseif m.type == "run_select" then
    draw_modal_title("START BATTLE", mx, my + 8, mw)
    local modes = { { "campaign", "Solo" }, { "infinite", "Infinite" }, { "mp_hotseat", "2P Duel" }, { "boss_rush", "Bosses" }, { "daily", "Daily" }, { "lab", "Lab" } }
    for i, md in ipairs(modes) do
      ui_w.button(ctx.ui, "rs_m_" .. md[1], mx + 20 + (i - 1) * 100, my + 42, 96, 28, md[2], { active = ctx.menuMode == md[1], style = "parch", onClick = function() ctx.menuMode = md[1]; audio.play("click") end })
    end
    for i, cid in ipairs(content.COMMANDER_ORDER) do
      local bx = mx + 24 + ((i - 1) % 3) * 200
      local by = my + 80 + math.floor((i - 1) / 3) * 28
      ui_w.button(ctx.ui, "rs_c_" .. cid, bx, by, 192, 24, content.COMMANDERS[cid].name, { active = ctx.menuCmd == cid, style = "parch", onClick = function() ctx.menuCmd = cid; audio.play("click") end })
    end
    love.graphics.setColor(P.ink); love.graphics.print("Select Arena (All 8 Biomes Unlocked):", mx + 24, my + 144)
    local stages = {
      { 1,  "Glade W1-3",   "ancient_forest" },   { 4,  "Cavern W4-6", "void_realm" },
      { 7,  "Canyon W7-9",  "volcanic_lands" },   { 10, "Frost W10-12","frozen_kingdom" },
      { 1,  "Sky Citadel",  "sky_citadel" },      { 4,  "Sunken",      "sunken_sanctum" },
      { 7,  "Caldera",      "obsidian_caldera" }, { 10, "Starlight",   "starlight_nexus" },
    }
    for i, s in ipairs(stages) do
      local sx = mx + 24 + ((i - 1) % 4) * 150
      local sy = my + 164 + math.floor((i - 1) / 4) * 72
      local active = (ctx.menuBiome == s[3])
      local bg = hd.get_bg(s[3])
      if bg then hd.draw_cover(bg, sx, sy, 142, 48, 1) end
      love.graphics.setColor(active and P.gold or P.plumDark)
      love.graphics.setLineWidth(active and 3 or 2)
      love.graphics.rectangle("line", sx, sy, 142, 48)
      local pick_arena = function()
        ctx.menuStartStage = s[1]
        ctx.menuBiome = s[3]
        audio.play("click")
      end
      ui_w.hitbox(ctx.ui, "rs_img_" .. s[3], sx, sy, 142, 48, pick_arena)
      ui_w.button(ctx.ui, "rs_s_" .. s[3], sx, sy + 48, 142, 18, s[2], { active = active, style = "parch", onClick = pick_arena })
    end
    ui_w.button(ctx.ui, "rs_code", mx + 144, my + mh - 44, 128, 32, "Army Code", { style = "sky", onClick = function() ctx.modal = { type = "mp_code" }; audio.play("click") end })
    ui_w.button(ctx.ui, "rs_back", mx + 24, my + mh - 44, 110, 32, "Back", { style = "parch", onClick = function() ctx.modal = nil; if ctx.screen == "menu" then audio.set_track("menu") end end })
    ui_w.button(ctx.ui, "rs_go", mx + mw - 184, my + mh - 44, 160, 32, ctx.menuMode == "mp_hotseat" and "START 2P" or "START BATTLE", { style = "gold", onClick = start_new_run })

  elseif m.type == "mp_code" then
    love.graphics.printf("ASYNC ARMY CODE CHALLENGE", mx, my + 14, mw, "center")
    local export_parts = {}
    local src_units = (ctx.state and ctx.state.units and #ctx.state.units > 0) and ctx.state.units or { { baseId = "ironclad" }, { baseId = "vanguard" }, { baseId = "skirmisher" }, { baseId = "arcanist" } }
    for i = 1, math.min(6, #src_units) do export_parts[#export_parts + 1] = src_units[i].baseId end
    local my_code = table.concat(export_parts, "-")
    love.graphics.setColor(P.ink)
    love.graphics.print("Your Squad Code: " .. my_code, mx + 24, my + 56)
    love.graphics.print("Paste Friend's Code (e.g. warg-arcanist-ironclad):", mx + 24, my + 98)
    ui_w.button(ctx.ui, "in_ac", mx + 24, my + 122, mw - 48, 32, (ctx.inputs.armyCode ~= "" and ctx.inputs.armyCode or "Tap to type code...") .. (ctx.textFocus == "armyCode" and "_" or ""), { active = ctx.textFocus == "armyCode", style = "parch", onClick = function() set_text_focus("armyCode") end })
    ui_w.button(ctx.ui, "ac_go", mx + 24, my + 172, 180, 32, "Challenge Rival!", { style = "gold", onClick = function()
      local code = tostring(ctx.inputs.armyCode or ""):lower()
      local rmap = { vanguard = "shieldbearer", sunblade = "shieldbearer", ironclad = "shieldbearer", skirmisher = "archer", arcanist = "disruptor", warg = "assassin", wisp = "healer" }
      local sp = {}
      local row = 0
      for tok in code:gmatch("[a-z]+") do
        if rmap[tok] and #sp < 6 then sp[#sp + 1] = { id = rmap[tok], row = row % 3, col = 4 - (row >= 3 and 1 or 0) }; row = row + 1 end
      end
      if #sp == 0 then notify("Enter valid hero IDs separated by -"); return end
      if not ctx.state then start_new_run() end
      local wdef = { wave = ctx.state.wave, biome = ctx.state.preferredBiome or "ancient_forest", name = "ARMY CODE DUEL", scale = 1.05, goldReward = 65, rerollReward = 1, spawns = sp }
      local rsvc = rng_mod.RngService.restore(ctx.state.rngSnap)
      ctx.combatSim = combat_mod.create_combat_sim(get_active_units(), wdef, ctx.state.relics, rsvc:stream("combat"), { metaUnlocks = ctx.meta.unlocks or {}, equippedSword = ctx.meta.equippedSword })
      ctx.state.rngSnap = rsvc:snapshot()
      set_text_focus(nil); ctx.modal = nil; ctx.screen = "combat"; audio.set_track("combat")
    end })
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 32, "Close", { style = "parch", onClick = function() set_text_focus(nil); ctx.modal = nil end })

  elseif m.type == "ember_details" then
    local acc = ctx.account or accounts.get_active()
    draw_modal_title("EMBERS WALLET  ·  LEDGER", mx, my + 10, mw)
    ui_w.rect_bevel(mx + 24, my + 48, mw - 48, 66, { 0.06, 0.09, 0.15, 1 }, P.gold, P.plumDark, P.gold)
    love.graphics.setColor(P.goldLight)
    love.graphics.printf(tostring(ctx.meta.embers or 0) .. " EMBERS", mx + 24, my + 58, mw - 48, "center")
    love.graphics.setColor(0.76, 0.84, 0.94)
    love.graphics.printf("Account: " .. acc.username .. "   ·   Earned In-Game Currency (Zero Real Money)", mx + 24, my + 84, mw - 48, "center")
    local oh, oe, ot, os_c, th, te, tt, ts_c = 0, 0, 0, 0, 0, 0, 0, 0
    for _, it in ipairs(store_cat.ITEMS) do
      local owned = accounts.owns(acc, it.id)
      if it.type == "character" then th = th + 1; if owned then oh = oh + 1 end
      elseif it.type == "sword" then ts_c = ts_c + 1; if owned or it.id == "sword_iron" then os_c = os_c + 1 end
      elseif it.type == "emote" then te = te + 1; if owned then oe = oe + 1 end
      elseif it.type == "theme" then tt = tt + 1; if owned then ot = ot + 1 end end
    end
    local sk_n = #(ctx.meta.unlocks or {})
    local stats_rows = {
      { "Skill Tree", sk_n .. " / 12 Unlocked" },
      { "Store Heroes", oh .. " / " .. th .. " Owned" },
      { "Forged Swords", os_c .. " / " .. ts_c .. " Owned" },
      { "Emotes / Themes", oe .. "/" .. te .. "  ·  " .. ot .. "/" .. tt },
    }
    for i, sr in ipairs(stats_rows) do
      local sx = mx + 24 + ((i - 1) % 2) * 300
      local sy = my + 128 + math.floor((i - 1) / 2) * 44
      ui_w.rect_bevel(sx, sy, 290, 36, { 0.96, 0.93, 0.82, 1 }, P.parchLight, P.parchShade, P.plumDark)
      love.graphics.setColor(P.ink); love.graphics.print(sr[1] .. ":  " .. sr[2], sx + 12, sy + 11)
    end
    ui_w.rect_bevel(mx + 24, my + 224, mw - 48, 84, { 0.08, 0.12, 0.20, 1 }, P.plumHi, P.plumDark, P.plumDark)
    love.graphics.setColor(P.goldLight); love.graphics.print("HOW TO EARN EMBERS:", mx + 38, my + 234)
    love.graphics.setColor(0.86, 0.90, 0.96)
    love.graphics.print("• Campaign Victory: +45 + 6/wave    • Full Clear: +60 + 6/wave", mx + 38, my + 256)
    love.graphics.print("• Defeat Progress: +10 + 4/wave     • Vault Bonus Pact: +25", mx + 38, my + 278)
    ui_w.button(ctx.ui, "ed_tree", mx + 24, my + mh - 44, 150, 32, "Skill Tree", { style = "sky", onClick = function() ctx.modal = { type = "meta_tree" }; audio.play("click") end })
    ui_w.button(ctx.ui, "ed_store", mx + 186, my + mh - 44, 150, 32, "Open Store", { style = "gold", onClick = function() ctx.modal = { type = "store" }; audio.play("click") end })
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 32, "Close", { style = "parch", onClick = function() ctx.modal = nil end })

  elseif m.type == "account" then
    local acc = ctx.account or accounts.get_active()
    if ctx.accTab == "settings" then ctx.accTab = "hub" end
    local cs_hdr = supabase.get_status()
    local disp_name = (not acc.isGuest and acc.username) or (cs_hdr.signedIn and (cs_hdr.email:match("^([^@]+)") or acc.username)) or "GUEST"
    draw_modal_title("ACCOUNT  ·  " .. string.upper(tostring(disp_name)), mx, my + 8, mw)
    local atabs = { { "hub", "Hub" }, { "profile", "Profile" }, { "heroes", "Heroes" }, { "reports", "Reports" }, { "switch", "Accounts" } }
    for idx, t in ipairs(atabs) do
      ui_w.button(ctx.ui, "atab_" .. t[1], mx + 24 + (idx - 1) * 119, my + 36, 113, 26, t[2], { active = ctx.accTab == t[1], style = "parch", onClick = function() ctx.accTab = t[1]; set_text_focus(nil); audio.play("click") end })
    end
    local frame_cols = {
      { 0.90, 0.72, 0.28 }, { 0.22, 0.80, 0.98 }, { 0.94, 0.32, 0.36 },
      { 0.30, 0.86, 0.50 }, { 0.74, 0.48, 0.98 }, { 0.82, 0.86, 0.92 },
    }
    local fcol = frame_cols[acc.frameColor or 1] or frame_cols[1]
    local titles = { "Forge Knight", "Slot Master", "Boss Slayer", "Arcane Ace", "Mythic Hunter", "Arena Legend" }

    local function do_logout()
      pcall(function()
        if supabase.is_signed_in() then
          local st_now = supabase.get_status()
          if st_now.dirty then
            local ok_s, snap = pcall(build_cloud_snapshot)
            if ok_s and snap then pcall(supabase.push_snapshot, snap, nil) end
          end
          supabase.sign_out(nil, { clear_local = true })
        end
        ctx.meta = save.load_meta()
        local _, g = accounts.sign_out()
        ctx.account = g or accounts.get_active()
        ctx.meta.equippedSword = store_cat.get_sword(ctx.account.equippedSword)
        P.apply_theme(store_cat.get_theme(ctx.account.equippedTheme))
        ctx.inputs.rename = ctx.account.username or "Guest"
        ctx.inputs.bio = ctx.account.bio or "Forge Challenger"
        ctx.delMsg = nil; ctx.delSubmitted = false
      end)
      ctx.modal = nil; set_text_focus(nil); audio.play("click"); notify("Logged out")
    end

    if ctx.accTab == "hub" or not ctx.accTab then
      ctx.accTab = "hub"
      local saved_r = save.load_battle_reports(acc.id)
      local wins_r = 0
      for _, r in ipairs(saved_r) do if r.outcome == "win" then wins_r = wins_r + 1 end end
      local wr = (#saved_r > 0) and math.floor((wins_r / #saved_r) * 100 + 0.5) or 0
      ui_w.rect_bevel(mx + 24, my + 70, mw - 48, 70, { 0.08, 0.11, 0.18, 1 }, fcol, P.plumDark, fcol)
      ui_w.rect_bevel(mx + 34, my + 79, 52, 52, { 0.05, 0.07, 0.12, 1 }, fcol, P.plumDark, fcol)
      local av_sp = hd.get_avatar(acc.avatar)
      if av_sp then
        local af = 46 / math.max(av_sp.w, av_sp.h)
        love.graphics.setColor(1, 1, 1)
        love.graphics.draw(av_sp.img, av_sp.quad, mx + 60 - av_sp.w * af / 2, my + 105 - av_sp.h * af / 2, 0, af, af)
      end
      love.graphics.setColor(1.0, 0.96, 0.82); love.graphics.print(acc.username .. "   [" .. (acc.titleBadge or "Forge Knight") .. "]", mx + 98, my + 82)
      love.graphics.setColor(fcol); love.graphics.print("Lv." .. (acc.level or 1) .. "   ·   " .. (ctx.meta.embers or 0) .. " Embers   ·   " .. (acc.bio or "Forge Challenger"), mx + 98, my + 102)
      love.graphics.setColor(0.76, 0.84, 0.94); love.graphics.print("Best W" .. (ctx.meta.bestWave or 0) .. "  ·  Wins " .. (ctx.meta.wins or 0) .. "  ·  WR " .. wr .. "%  ·  " .. store_cat.get_sword(acc.equippedSword).name, mx + 98, my + 120)

      local cards = {
        { id = "meta_tree",  title = "SKILL TREE",  sub = "Unlock 12 permanent perks",    col = { 0.96, 0.81, 0.37 } },
        { id = "hero_forge", title = "HERO FORGE",  sub = "Create & save custom heroes",  col = { 0.32, 0.78, 0.98 } },
        { id = "codex",      title = "COLLECTION",  sub = "Units, bosses, cores & book",  col = { 0.34, 0.88, 0.54 } },
        { id = "store",      title = "STORE",       sub = "Heroes, emotes & 8 themes",    col = { 0.96, 0.56, 0.24 } },
      }
      for idx, c in ipairs(cards) do
        local cx_c = mx + 24 + ((idx - 1) % 2) * 300
        local cy_c = my + 152 + math.floor((idx - 1) / 2) * 84
        ui_w.rect_bevel(cx_c, cy_c, 290, 74, { 0.10, 0.14, 0.23, 1 }, c.col, P.plumDark, c.col)
        love.graphics.setColor(c.col); love.graphics.print(c.title, cx_c + 16, cy_c + 16)
        love.graphics.setColor(0.84, 0.88, 0.94); love.graphics.print(c.sub, cx_c + 16, cy_c + 40)
        ui_w.button(ctx.ui, "hub_" .. c.id, cx_c + 206, cy_c + 21, 72, 32, "OPEN", { style = "gold", onClick = function() ctx.modal = { type = c.id }; if c.id == "store" or c.id == "meta_tree" or c.id == "hero_forge" then pull_cloud_now(false) end; audio.play("click") end })
      end
      -- Clean Auto-Sync status bar + Log Out + Delete Account + Done (ZERO overlap!)
      local cs = cs_hdr
      if cs.signedIn then
        local em_short = tostring(cs.email or "")
        if #em_short > 26 then em_short = em_short:sub(1, 24) .. ".." end
        local is_err = (cs.status == "error")
        local is_busy = (cs.status == "syncing" or cs.status == "pending")
        local st_txt = is_err and ("ERR: " .. tostring(cs.lastError or "offline")) or (is_busy and "SYNCING..." or ("SYNCED" .. (cs.lastSyncAt and (" · " .. cs.lastSyncAt) or "")))
        local st_col = is_err and P.crimson or (is_busy and P.gold or P.jade)
        ui_w.rect_bevel(mx + 24, my + 322, mw - 48, 52, { 0.06, 0.09, 0.15, 1 }, is_err and P.crimson or { 0.24, 0.34, 0.50 }, P.plumDark, is_err and P.crimson or { 0.24, 0.34, 0.50 })
        love.graphics.setColor(P.gold); love.graphics.print(em_short, mx + 34, my + 328)
        love.graphics.setColor(st_col)
        if is_err then
          love.graphics.push()
          love.graphics.translate(mx + 34, my + 346)
          love.graphics.scale(0.84, 0.84)
          local ok_p = pcall(love.graphics.printf, st_txt, 0, 0, 352, "left")
          if not ok_p then pcall(love.graphics.print, "ERR: Sync failed", 0, 0) end
          love.graphics.pop()
        else
          love.graphics.print(st_txt, mx + 34, my + 350)
        end
        ui_w.button(ctx.ui, "cl_out", mx + 336, my + 334, 78, 28, "Log Out", { style = "parch", onClick = do_logout })
        ui_w.button(ctx.ui, "cl_del", mx + 420, my + 334, 114, 28, "Delete Account", { style = "crimson", onClick = function()
          ctx.delMsg = nil; ctx.delMsgOk = false; ctx.delSubmitted = false
          ctx.inputs.delDetails = ""; ctx.inputs.delConfirm = ""
          ctx.modal = { type = "delete_account" }; audio.play("click")
        end })
        ui_w.button(ctx.ui, "m_close", mx + 540, my + 334, 68, 28, "Done", { style = "gold", onClick = function() set_text_focus(nil); ctx.modal = nil; ctx.paused = false end })
      else
        ui_w.button(ctx.ui, "cl_auth", mx + 24, my + 332, mw - 156, 36, "Sign In / Sign Up", { style = "gold", onClick = function()
          ctx.modal = nil; ctx.cloudMsg = nil; ctx.screen = "auth"; audio.play("click")
        end })
        ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + 332, 96, 36, "Done", { style = "parch", onClick = function() set_text_focus(nil); ctx.modal = nil; ctx.paused = false end })
      end

    elseif ctx.accTab == "profile" then
      ui_w.rect_bevel(mx + 24, my + 70, 56, 56, { 0.06, 0.08, 0.14, 1 }, fcol, P.plumDark, fcol)
      local av_sp = hd.get_avatar(acc.avatar)
      if av_sp then
        local af = 50 / math.max(av_sp.w, av_sp.h)
        love.graphics.setColor(1, 1, 1)
        love.graphics.draw(av_sp.img, av_sp.quad, mx + 52 - av_sp.w * af / 2, my + 98 - av_sp.h * af / 2, 0, af, af)
      end
      love.graphics.setColor(P.ink)
      love.graphics.print(acc.username .. "   [" .. (acc.titleBadge or "Forge Knight") .. "]   Lv." .. (acc.level or 1), mx + 92, my + 74)
      love.graphics.setColor(P.inkSoft); love.graphics.print("Bio: " .. (acc.bio or "Forge Challenger") .. "   ·   Embers: " .. (ctx.meta.embers or 0), mx + 92, my + 92)
      local xp_need = 100 + math.max(0, (acc.level or 1) - 1) * 60
      local xp_pct = math.min(1, (acc.xp or 0) / math.max(1, xp_need))
      ui_w.rect_bevel(mx + 92, my + 110, 420, 12, { 0.10, 0.12, 0.18, 1 }, P.plumDark, P.plumDark, P.plumDark)
      love.graphics.setColor(0.32, 0.78, 0.96); love.graphics.rectangle("fill", mx + 93, my + 111, 418 * xp_pct, 10)

      love.graphics.setColor(P.ink); love.graphics.print("Avatar:", mx + 24, my + 144)
      local avs = { "vanguard", "sunblade", "ironclad", "skirmisher", "arcanist", "sunweaver", "warg" }
      for idx, av in ipairs(avs) do
        local ax, ay = mx + 90 + (idx - 1) * 56, my + 132
        local act = (acc.avatar == av)
        ui_w.rect_bevel(ax, ay, 46, 40, { 0.08, 0.11, 0.18, 1 }, act and fcol or P.plumDark, P.plumDark, act and fcol or P.plumDark)
        local asp = hd.get_avatar(av)
        if asp then
          local af = 34 / math.max(asp.w, asp.h)
          love.graphics.setColor(1, 1, 1)
          love.graphics.draw(asp.img, asp.quad, ax + 23 - asp.w * af / 2, ay + 20 - asp.h * af / 2, 0, af, af)
        end
        ui_w.hitbox(ctx.ui, "av_" .. av, ax, ay, 46, 40, function() accounts.update_profile(acc, { avatar = av }); sync_cloud_now(); audio.play("click") end)
      end

      love.graphics.setColor(P.ink); love.graphics.print("Frame:", mx + 24, my + 186)
      for idx, col in ipairs(frame_cols) do
        local fx_c, fy_c = mx + 90 + (idx - 1) * 44, my + 180
        love.graphics.setColor(col); love.graphics.rectangle("fill", fx_c, fy_c, 34, 22)
        love.graphics.setColor((acc.frameColor or 1) == idx and { 1, 1, 1 } or P.plumDark)
        love.graphics.setLineWidth((acc.frameColor or 1) == idx and 3 or 1); love.graphics.rectangle("line", fx_c, fy_c, 34, 22)
        ui_w.hitbox(ctx.ui, "fc_" .. idx, fx_c, fy_c, 34, 22, function() accounts.update_profile(acc, { frameColor = idx }); sync_cloud_now(); audio.play("click") end)
      end

      love.graphics.setColor(P.ink); love.graphics.print("Badge:", mx + 24, my + 216)
      for idx, tt in ipairs(titles) do
        ui_w.button(ctx.ui, "tb_" .. idx, mx + 90 + ((idx - 1) % 3) * 168, my + 210 + math.floor((idx - 1) / 3) * 26, 160, 22, tt, { active = (acc.titleBadge or "Forge Knight") == tt, style = "parch", onClick = function() accounts.update_profile(acc, { titleBadge = tt }); sync_cloud_now(); audio.play("click") end })
      end

      love.graphics.setColor(P.ink); love.graphics.print("Name:", mx + 24, my + 276)
      ui_w.button(ctx.ui, "in_ren", mx + 90, my + 270, 320, 26, (ctx.inputs.rename or "") .. (ctx.textFocus == "rename" and "_" or ""), { active = ctx.textFocus == "rename", style = "parch", onClick = function() set_text_focus("rename") end })
      ui_w.button(ctx.ui, "btn_ren", mx + 418, my + 270, 108, 26, "Save Name", { style = "gold", onClick = function()
        local ok, res = accounts.rename(acc, ctx.inputs.rename)
        if ok then ctx.account = res; sync_cloud_now(); notify("Renamed to " .. res.username); set_text_focus(nil) else notify(res) end
      end })
      love.graphics.setColor(P.ink); love.graphics.print("Bio:", mx + 24, my + 310)
      ui_w.button(ctx.ui, "in_bio", mx + 90, my + 304, 320, 26, (ctx.inputs.bio or "") .. (ctx.textFocus == "bio" and "_" or ""), { active = ctx.textFocus == "bio", style = "parch", onClick = function() set_text_focus("bio") end })
      ui_w.button(ctx.ui, "btn_bio", mx + 418, my + 304, 108, 26, "Save Bio", { style = "sky", onClick = function()
        accounts.update_profile(acc, { bio = ctx.inputs.bio }); sync_cloud_now(); set_text_focus(nil); notify("Bio updated!")
      end })

    elseif ctx.accTab == "switch" then
      local list = accounts.list()
      love.graphics.setColor(P.ink); love.graphics.print("Saved Accounts (" .. #list .. "):", mx + 24, my + 74)
      for idx = 1, math.min(4, #list) do
        local sa = list[idx]
        ui_w.button(ctx.ui, "swa_" .. sa.id, mx + 24 + (idx - 1) * 146, my + 96, 138, 28, sa.username, { active = sa.id == acc.id, style = "sky", onClick = function()
          local ok, res = accounts.switch(sa.id)
          if ok then
            ctx.account = res
            ctx.meta.embers = math.max(0, math.floor(tonumber(res.embers) or 0))
            ctx.meta.equippedSword = store_cat.get_sword(res.equippedSword)
            save.save_meta(ctx.meta)
            P.apply_theme(store_cat.get_theme(res.equippedTheme))
            ctx.inputs.rename = res.username; notify("Switched: " .. res.username)
          end
        end })
      end
      if cs_hdr.signedIn then
        ui_w.button(ctx.ui, "btn_lo", mx + mw - 124, my + 132, 100, 26, "Log Out", { style = "crimson", onClick = do_logout })
      elseif not acc.isGuest then
        ui_w.button(ctx.ui, "btn_lo", mx + mw - 124, my + 132, 100, 26, "Sign Out", { style = "crimson", onClick = do_logout })
      end
      ui_w.button(ctx.ui, "sw_auth_open", mx + 24, my + 170, mw - 48, 36, "Sign In / Sign Up", { style = "gold", onClick = function()
        ctx.modal = nil; ctx.cloudMsg = nil; ctx.screen = "auth"; audio.play("click")
      end })

    elseif ctx.accTab == "heroes" then
      local owned_sh = {}
      for _, it in ipairs(store_cat.by_type("character")) do
        if accounts.owns(acc, it.id) then owned_sh[#owned_sh + 1] = it end
      end
      love.graphics.setColor(P.ink); love.graphics.print("Owned Store Heroes (" .. #owned_sh .. "):", mx + 24, my + 74)
      ui_w.button(ctx.ui, "ah_sto", mx + mw - 140, my + 68, 116, 24, "Open Store", { style = "sky", onClick = function() ctx.modal = { type = "store" }; ctx.storeTab = "character"; audio.play("click") end })
      local hy = my + 98
      if #owned_sh == 0 then
        love.graphics.setColor(P.inkSoft); love.graphics.print("No Store heroes owned yet. Unlock them with Embers in Store!", mx + 24, hy + 4)
        hy = hy + 30
      else
        for idx = 1, math.min(3, #owned_sh) do
          local sh = owned_sh[idx]
          local is_st = (acc.starterHeroId == sh.id)
          local is_av = (acc.avatar == sh.sprite)
          ui_w.rect_bevel(mx + 24, hy, mw - 48, 34, is_st and { 0.85, 0.96, 0.85, 1 } or { 0.96, 0.93, 0.82, 1 }, P.parchLight, P.parchShade, P.plumDark)
          local sp = hd.get_sprite(sh.sprite or sh.unitId)
          if sp then
            local sf = 28 / math.max(sp.w, sp.h)
            love.graphics.setColor(1, 1, 1)
            love.graphics.draw(sp.img, sp.quad, mx + 44 - sp.w * sf / 2, hy + 17 - sp.h * sf / 2, 0, sf, sf)
          end
          love.graphics.setColor(P.ink); love.graphics.print(sh.name .. (is_st and " [STARTER]" or ""), mx + 64, hy + 10)
          ui_w.button(ctx.ui, "sh_av_" .. sh.id, mx + mw - 216, hy + 5, 80, 24, is_av and "Avatar*" or "Avatar", { active = is_av, style = "parch", onClick = function()
            accounts.update_profile(acc, { avatar = sh.sprite }); audio.play("click"); notify(sh.name .. " set as Avatar!")
          end })
          ui_w.button(ctx.ui, "sh_us_" .. sh.id, mx + mw - 128, hy + 5, 96, 24, is_st and "Equipped" or "Use Hero", { active = is_st, style = "gold", onClick = function()
            accounts.update_profile(acc, { starterHeroId = sh.id, avatar = sh.sprite })
            if ctx.state and ctx.screen == "prep" then
              ctx.state.deployedStoreHeroes = ctx.state.deployedStoreHeroes or {}
              if not has(ctx.state.deployedStoreHeroes, sh.id) and #ctx.state.units < ctx.state.armyCap then
                local u = units_mod.create_unit(sh.unitId or "vanguard", 0, (sh.unitId == "arcanist" or sh.unitId == "skirmisher") and 0 or 2, { advanced = true })
                u.name = sh.name; u.storeHeroId = sh.id
                ctx.state.units[#ctx.state.units + 1] = u
                ctx.state.deployedStoreHeroes[#ctx.state.deployedStoreHeroes + 1] = sh.id
              end
            end
            audio.play("evolve"); sync_cloud_now(); notify(sh.name .. " equipped as Starter!")
          end })
          hy = hy + 38
        end
      end
      local chs = custom_heroes.load_all()
      ui_w.button(ctx.ui, "ah_new", mx + 24, hy + 6, 150, 26, "+ Create Custom", { style = "gold", onClick = function()
        ctx.heroDraft = { id = nil, baseId = "vanguard", element = "fire", trait = "loyal", primaryIdx = 1, secondaryIdx = 2, crest = "*", stats = { hp = 3, atk = 3, arm = 2, spd = 2 } }
        ctx.inputs.heroName = "Dawn Warden"
        ctx.modal = { type = "hero_forge" }
        pull_cloud_now(false)
      end })
      for idx = 1, math.min(3, #chs) do
        local h = chs[idx]
        local ry = hy + 38 + (idx - 1) * 32
        if ry > my + mh - 66 then break end
        love.graphics.setColor(P.ink); love.graphics.print(h.name .. " (" .. h.baseId .. " · " .. (h.element ~= "" and h.element or "steel") .. ")", mx + 24, ry + 6)
        local dep_uid = nil
        if ctx.state and ctx.state.units then
          for _, du in ipairs(ctx.state.units) do
            if du.customHeroId == h.id then dep_uid = du.uid; break end
          end
        end
        ui_w.button(ctx.ui, "ah_ed_" .. h.id, mx + mw - 242, ry, 56, 24, "Edit", { style = "parch", onClick = function()
          local stc = h.stats or {}
          ctx.heroDraft = { id = h.id, baseId = h.baseId, element = h.element or "", trait = h.trait or "loyal", primaryIdx = h.primaryIdx or 1, secondaryIdx = h.secondaryIdx or 2, crest = h.crest or "*", stats = { hp = stc.hp or 0, atk = stc.atk or 0, arm = stc.arm or 0, spd = stc.spd or 0 } }
          ctx.inputs.heroName = h.name or "Champion"
          ctx.modal = { type = "hero_forge" }
          audio.play("click")
        end })
        if dep_uid and ctx.screen == "prep" then
          ui_w.button(ctx.ui, "ah_rm_" .. h.id, mx + mw - 180, ry, 80, 24, "Remove", { style = "plum", onClick = function()
            local ok, res = remove_deployed_unit(dep_uid)
            if ok then notify(h.name .. " removed from squad!") else notify(res) end
            audio.play("click")
          end })
        else
          ui_w.button(ctx.ui, "ah_dep_" .. h.id, mx + mw - 180, ry, 80, 24, "Deploy", { style = "sky", onClick = function()
            if ctx.state and ctx.screen == "prep" then
              if #ctx.state.units >= 9 then
                notify("All 9 squad slots full! Remove or Replace a hero first.")
                return
              end
              local fr, fc = find_free_deploy_cell((h.baseId == "arcanist" or h.baseId == "skirmisher") and 0 or 2)
              local cu = custom_heroes.build_unit(h, fr, fc)
              cu.benched = false
              ctx.state.units[#ctx.state.units + 1] = cu
              ensure_new_unit_active(cu)
              ctx.selectedUid = cu.uid
              ctx.stateSavedAt = os.time()
              save.save_run(ctx.state.saveSlot, ctx.state)
              sync_cloud_now()
              notify(h.name .. " deployed!")
            else notify("Start a run first to deploy") end
          end })
        end
        ui_w.button(ctx.ui, "ah_del_" .. h.id, mx + mw - 92, ry, 68, 24, "Delete", { style = "crimson", onClick = function() custom_heroes.delete(h.id); sync_cloud_now(); notify("Deleted") end })
      end
      if #chs == 0 then love.graphics.setColor(P.inkSoft); love.graphics.print("No custom heroes yet. Tap '+ Create Custom'!", mx + 186, hy + 12) end

    elseif ctx.accTab == "reports" then
      local saved = save.load_battle_reports(acc.id)
      local filtered = {}
      for _, r in ipairs(saved) do
        local oc = tostring(r.outcome or ""):lower()
        local is_loss = (oc == "lose" or oc == "loss" or oc == "defeat")
        if ctx.reportFilter == "all" or (ctx.reportFilter == "win" and oc == "win") or (ctx.reportFilter == "loss" and is_loss) then
          filtered[#filtered + 1] = r
        end
      end
      ui_w.button(ctx.ui, "rf_all", mx + 24,  my + 72, 82, 24, "All(" .. #saved .. ")", { active = ctx.reportFilter == "all", style = "parch", onClick = function() ctx.reportFilter = "all" end })
      ui_w.button(ctx.ui, "rf_win", mx + 112, my + 72, 66, 24, "Wins", { active = ctx.reportFilter == "win", style = "parch", onClick = function() ctx.reportFilter = "win" end })
      ui_w.button(ctx.ui, "rf_los", mx + 184, my + 72, 74, 24, "Losses", { active = ctx.reportFilter == "loss", style = "parch", onClick = function() ctx.reportFilter = "loss" end })
      ui_w.button(ctx.ui, "ar_bug", mx + mw - 238, my + 72, 108, 24, "Bug Report", { style = "sky", onClick = function() ctx.legalTab = "report"; ctx.modal = { type = "legal" } end })
      ui_w.button(ctx.ui, "ar_clr", mx + mw - 124, my + 72, 100, 24, "Clear All", { style = "crimson", onClick = function() save.clear_battle_reports(acc.id); ctx.expandedReportId = nil; notify("Reports cleared") end })
      if #filtered == 0 then
        ui_w.rect_bevel(mx + 24, my + 116, mw - 48, 90, { 0.96, 0.93, 0.84, 1 }, P.parchLight, P.parchShade, P.plumDark)
        love.graphics.setColor(P.inkSoft)
        love.graphics.printf(#saved == 0 and "No saved battle reports yet.\nPlay a wave and your full damage breakdown will save here automatically!" or "No reports match this filter.", mx + 36, my + 142, mw - 72, "center")
      else
        local ry = my + 104
        for idx = 1, math.min(6, #filtered) do
          local r = filtered[idx]
          local is_open = (ctx.expandedReportId == r.id)
          local rh = is_open and 62 or 28
          local oc = tostring(r.outcome or "?"):lower()
          love.graphics.setColor(oc == "win" and { 0.84, 0.96, 0.84, 1 } or { 0.98, 0.86, 0.86, 1 })
          love.graphics.rectangle("fill", mx + 24, ry, mw - 48, rh)
          love.graphics.setColor(oc == "win" and { 0.16, 0.56, 0.24, 1 } or { 0.68, 0.16, 0.18, 1 })
          love.graphics.setLineWidth(2); love.graphics.rectangle("line", mx + 24, ry, mw - 48, rh)
          love.graphics.setColor(P.ink)
          local lbl = (oc == "win" and "WIN" or "LOSS") .. "  ·  W" .. tostring(r.wave or "?") .. " (" .. tostring(r.mode or "campaign") .. ")  ·  " .. tostring(r.duration or 0) .. "s  ·  DMG " .. tostring(r.totalDmg or 0) .. (is_open and "  [-]" or "  [+]")
          love.graphics.print(lbl, mx + 34, ry + 7)
          if is_open then
            local txt = ""
            for ui_i = 1, math.min(4, #(r.units or {})) do
              txt = txt .. (r.units[ui_i].name or "?") .. ": " .. tostring(r.units[ui_i].damage or 0) .. "   "
            end
            love.graphics.setColor(P.inkSoft); love.graphics.print(txt ~= "" and txt or "No unit breakdown saved.", mx + 34, ry + 34)
          end
          local rid = r.id
          ui_w.hitbox(ctx.ui, "rep_row_" .. idx, mx + 24, ry, mw - 48, rh, function()
            ctx.expandedReportId = (ctx.expandedReportId == rid) and nil or rid
          end)
          ry = ry + rh + 5
          if ry > my + mh - 56 then break end
        end
      end
    end
    if ctx.accTab ~= "hub" then
      ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Done", { style = "gold", onClick = function() set_text_focus(nil); ctx.modal = nil; ctx.paused = false end })
    end

  elseif m.type == "delete_account" then
    local acc = ctx.account or accounts.get_active()
    local cs = supabase.get_status()
    draw_modal_title("DELETE ACCOUNT REQUEST", mx, my + 10, mw)
    love.graphics.setColor(P.crimson)
    love.graphics.printf("Submit a request to permanently delete your account & saved cloud data.", mx + 24, my + 42, mw - 48, "center")
    ui_w.rect_bevel(mx + 24, my + 66, mw - 48, 36, { 0.08, 0.11, 0.18, 1 }, P.crimson, P.plumDark, P.crimson)
    love.graphics.setColor(P.goldLight)
    love.graphics.printf("Account: " .. tostring(acc.username or "Player") .. "   ·   " .. tostring(cs.email or ""), mx + 36, my + 77, mw - 72, "center")
    love.graphics.setColor(P.ink); love.graphics.print("Reason:", mx + 24, my + 120)
    local reasons = {
      { "privacy", "Privacy" }, { "switching_account", "Switch Acc" },
      { "taking_break", "Break" }, { "bugs", "Bugs" }, { "other", "Other" },
    }
    for i, r in ipairs(reasons) do
      ui_w.button(ctx.ui, "dr_" .. r[1], mx + 86 + (i - 1) * 106, my + 114, 100, 26, r[2], { active = (ctx.delReason == r[1]), style = "parch", onClick = function() ctx.delReason = r[1]; audio.play("click") end })
    end
    love.graphics.setColor(P.ink); love.graphics.print("Details (optional):", mx + 24, my + 158)
    ui_w.button(ctx.ui, "in_del_det", mx + 24, my + 178, mw - 48, 34, (ctx.inputs.delDetails ~= "" and ctx.inputs.delDetails or "Tap to add details...") .. (ctx.textFocus == "delDetails" and "_" or ""), { active = ctx.textFocus == "delDetails", style = "parch", onClick = function() set_text_focus("delDetails") end })
    love.graphics.setColor(P.ink); love.graphics.print("Type DELETE to confirm:", mx + 24, my + 228)
    ui_w.button(ctx.ui, "in_del_cf", mx + 196, my + 222, 220, 30, (ctx.inputs.delConfirm or "") .. (ctx.textFocus == "delConfirm" and "_" or ""), { active = ctx.textFocus == "delConfirm", style = "parch", onClick = function() set_text_focus("delConfirm") end })
    if ctx.delMsg then
      love.graphics.setColor(ctx.delMsgOk and { 0.12, 0.50, 0.22, 1 } or P.crimson)
      love.graphics.printf(tostring(ctx.delMsg), mx + 24, my + 266, mw - 48, "center")
    end
    ui_w.button(ctx.ui, "del_back", mx + 24, my + mh - 46, 110, 32, "Back", { style = "parch", onClick = function() set_text_focus(nil); ctx.accTab = "hub"; ctx.modal = { type = "account" }; audio.play("click") end })
    ui_w.button(ctx.ui, "del_sub", mx + 148, my + mh - 46, 220, 32, ctx.delSubmitted and "REQUEST SENT" or "Submit Delete Request", { style = "crimson", disabled = ctx.delSubmitted, onClick = function()
      set_text_focus(nil)
      local cf = tostring(ctx.inputs.delConfirm or ""):gsub("^%s+", ""):gsub("%s+$", ""):upper()
      if cf ~= "DELETE" then ctx.delMsg = "Please type DELETE to confirm."; ctx.delMsgOk = false; return end
      ctx.delMsg = "Submitting request..."; ctx.delMsgOk = true
      pcall(supabase.submit_deletion_request, ctx.delReason, ctx.inputs.delDetails, acc.username, function(r)
        if r and r.ok then
          ctx.delSubmitted = true
          ctx.delMsg = "Request submitted! We will process your account deletion."
          ctx.delMsgOk = true
          notify("Deletion request submitted!")
        else
          ctx.delMsg = (r and r.error) or "Failed to submit request."
          ctx.delMsgOk = false
        end
      end)
    end })
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 46, 96, 32, "Close", { style = "parch", onClick = function() set_text_focus(nil); ctx.modal = nil end })

  elseif m.type == "store" then
    local acc = ctx.account or accounts.get_active()
    reconcile_embers()
    draw_modal_title("STORE  ·  " .. tostring(acc.embers or 0) .. " EMBERS", mx, my + 8, mw)
    local function utf8_chars(str)
      local chars = {}
      local i, len = 1, #str
      while i <= len do
        local b = str:byte(i)
        local n = (b < 0x80) and 1 or ((b >= 0xF0) and 4 or ((b >= 0xE0) and 3 or ((b >= 0xC0) and 2 or 1)))
        if i + n - 1 > len then break end
        chars[#chars + 1] = str:sub(i, i + n - 1)
        i = i + n
      end
      return chars
    end
    local function fit_text(str, max_w)
      local s = tostring(str or "")
      local fnt = love.graphics.getFont and love.graphics.getFont() or nil
      if not fnt or not fnt.getWidth then
        local chars = utf8_chars(s)
        local lim = math.max(8, math.floor(max_w / 6.5))
        return #chars > lim and (table.concat(chars, "", 1, lim - 2) .. "..") or s
      end
      local ok_w, full_w = pcall(function() return fnt:getWidth(s) end)
      if ok_w and full_w <= max_w then return s end
      local chars = utf8_chars(s)
      local ell = ".."
      local n = #chars
      while n > 1 do
        local cand = table.concat(chars, "", 1, n) .. ell
        local ok_c, cw = pcall(function() return fnt:getWidth(cand) end)
        if ok_c and cw <= max_w then return cand end
        n = n - 1
      end
      return ell
    end
    local tabs = { { "pack", "Packs ($)" }, { "character", "Heroes (9)" }, { "sword", "Swords (6)" }, { "emote", "Emotes (6)" }, { "theme", "Themes (8)" } }
    for i, t in ipairs(tabs) do
      ui_w.button(ctx.ui, "st_t_" .. t[1], mx + 24 + (i - 1) * 119, my + 38, 113, 26, t[2], { active = ctx.storeTab == t[1], style = "parch", onClick = function() ctx.storeTab = t[1]; audio.play("click") end })
    end
    if ctx.storeTab == "pack" then
      local fnt_st = love.graphics.getFont and love.graphics.getFont() or nil
      local function st_tw(s)
        local ok_w, w = pcall(function() return fnt_st and fnt_st:getWidth(s) or (#tostring(s) * 6.8) end)
        return ok_w and w or (#tostring(s) * 6.8)
      end
      for i, pk in ipairs(store_cat.PACKS) do
        local bx = mx + 24 + ((i - 1) % 2) * 300
        local by = my + 74 + math.floor((i - 1) / 2) * 62
        local pc = pk.color or P.gold
        ui_w.rect_bevel(bx, by, 290, 54, { 0.08, 0.12, 0.20, 1 }, pc, P.plumDark, pc)
        hd.draw_pack_icon(pk, bx + 25, by + 27, 10, ctx.bv.time)
        love.graphics.setColor(pc); love.graphics.print(fit_text(pk.name, 160), bx + 46, by + 9)
        love.graphics.setColor(0.84, 0.88, 0.94)
        love.graphics.push()
        love.graphics.translate(bx + 46, by + 30)
        love.graphics.scale(0.84, 0.84)
        love.graphics.print(fit_text(pk.desc, 190), 0, 0)
        love.graphics.pop()
        local pid = pk.id
        ui_w.button(ctx.ui, "pk_" .. pid, bx + 214, by + 12, 68, 30, pk.price, { style = "gold", onClick = function()
          ctx.modal = { type = "pack_checkout", packId = pid }; audio.play("click")
        end })
      end
      local bk_x = mx + 24
      local bk_y = my + mh - 36
      love.graphics.setColor(P.inkSoft)
      love.graphics.print("Banked: ", bk_x, bk_y)
      bk_x = bk_x + st_tw("Banked: ")
      local gt = tostring(acc.bankedGems or 0)
      love.graphics.setColor(0.22, 0.78, 0.98)
      love.graphics.print(gt, bk_x, bk_y)
      bk_x = bk_x + st_tw(gt) + 10
      hd.draw_astral_gem(bk_x, bk_y + 7, 6, ctx.bv.time)
      bk_x = bk_x + 18
      local ct = tostring(acc.bankedCoins or 0)
      love.graphics.setColor(0.96, 0.72, 0.30)
      love.graphics.print(ct, bk_x, bk_y)
      bk_x = bk_x + st_tw(ct) + 10
      hd.draw_valor_coin(bk_x, bk_y + 7, 6, ctx.bv.time)
      bk_x = bk_x + 16
      local note_max = (mx + mw - 134) - bk_x
      if note_max > 60 then
        love.graphics.setColor(P.inkSoft)
        love.graphics.print(fit_text("· Auto-added to next run", note_max), bk_x, bk_y)
      end
      ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Done", { style = "gold", onClick = function() ctx.modal = nil end })
    else
    local list = store_cat.by_type(ctx.storeTab)
    local is_5row = (#list > 8)
    local card_h = is_5row and 46 or 50
    local row_step = is_5row and 52 or 58
    for i, it in ipairs(list) do
      local bx = mx + 24 + ((i - 1) % 2) * 300
      local by = my + 72 + math.floor((i - 1) / 2) * row_step
      local owned = accounts.owns(acc, it.id) or (it.id == "sword_iron")
      local is_eq = (it.type == "theme" and acc.equippedTheme == it.id) or (it.type == "sword" and (acc.equippedSword or "sword_iron") == it.id)
      ui_w.rect_bevel(bx, by, 290, card_h, is_eq and { 0.80, 0.96, 0.84, 1 } or owned and { 0.88, 0.94, 0.86, 1 } or { 0.96, 0.93, 0.82, 1 }, P.parchLight, P.parchShade, P.plumDark)
      if it.type == "character" then
        local sp = hd.get_sprite(it.sprite or it.unitId)
        if sp then
          local s_fit = (card_h - 8) / math.max(sp.w, sp.h)
          love.graphics.setColor(1, 1, 1)
          love.graphics.draw(sp.img, sp.quad, bx + 25 - sp.w * s_fit / 2, by + card_h / 2 - sp.h * s_fit / 2, 0, s_fit, s_fit)
        end
        love.graphics.setColor(P.ink); love.graphics.print(fit_text(it.name, 148), bx + 48, by + 5)
        love.graphics.setColor(P.inkSoft); love.graphics.print(fit_text(it.desc, 148), bx + 48, by + (is_5row and 23 or 26))
      elseif it.type == "sword" then
        local sc = it.color or { 0.80, 0.84, 0.88 }
        ui_w.rect_bevel(bx + 6, by + 7, 36, 36, { 0.09, 0.12, 0.20, 1 }, sc, P.plumDark, sc)
        love.graphics.push()
        love.graphics.translate(bx + 24, by + 25)
        love.graphics.rotate(-0.78)
        love.graphics.setColor(sc[1], sc[2], sc[3], 1)
        love.graphics.polygon("fill", -3, 7, -3, -10, 0, -14, 3, -10, 3, 7)
        love.graphics.setColor(1, 1, 1, 0.65)
        love.graphics.rectangle("fill", -1, -11, 2, 16)
        love.graphics.setColor(0.95, 0.78, 0.28, 1)
        love.graphics.rectangle("fill", -7, 6, 14, 3)
        love.graphics.rectangle("fill", -2, 9, 4, 6)
        love.graphics.pop()
        love.graphics.setColor(P.ink); love.graphics.print(fit_text(it.name, 148), bx + 48, by + 6)
        love.graphics.setColor(P.inkSoft); love.graphics.print(fit_text(it.desc, 148), bx + 48, by + 26)
      else
        love.graphics.setColor(P.ink); love.graphics.print(fit_text(it.name, 188), bx + 8, by + 6)
        love.graphics.setColor(P.inkSoft); love.graphics.print(fit_text(it.desc, 188), bx + 8, by + 26)
      end
      local can_dep = owned and it.type == "character" and ctx.state and ctx.screen == "prep" and not has(ctx.state.deployedStoreHeroes, it.id)
      local lbl = can_dep and "DEPLOY" or (owned and ((it.type == "theme" or it.type == "sword") and (is_eq and "ACTIVE" or "EQUIP") or "OWNED") or (tostring(it.cost) .. " Emb"))
      ui_w.button(ctx.ui, "sb_" .. it.id, bx + 204, by + math.floor((card_h - 30) / 2), 78, 30, lbl, { style = can_dep and "crimson" or (owned and "sky" or "gold"), onClick = function()
        if can_dep then
          if #ctx.state.units >= math.min(9, ctx.state.armyCap) then notify("Army cap reached!"); return end
          local fr, fc = find_free_deploy_cell((it.unitId == "arcanist" or it.unitId == "skirmisher") and 0 or 2)
          local u = units_mod.create_unit(it.unitId or "vanguard", fr, fc, { advanced = true })
          u.name = it.name; u.storeHeroId = it.id; u.benched = false
          ctx.state.units[#ctx.state.units + 1] = u
          ensure_new_unit_active(u)
          ctx.state.deployedStoreHeroes = ctx.state.deployedStoreHeroes or {}
          ctx.state.deployedStoreHeroes[#ctx.state.deployedStoreHeroes + 1] = it.id
          ctx.selectedUid = u.uid; audio.play("evolve"); notify(it.name .. " deployed!"); return
        end
        acc.embers = math.max(0, math.floor(tonumber(ctx.meta.embers) or 0))
        local ok, res = accounts.buy_item(acc, it.id)
        if ok then
          ctx.meta.embers = math.max(0, math.floor(tonumber(acc.embers) or 0))
          if it.type == "theme" then P.apply_theme(store_cat.get_theme(it.id)) end
          if it.type == "sword" then
            local sw = store_cat.get_sword(it.id)
            ctx.meta.equippedSword = sw
            if ctx.combatSim and not ctx.combatSim.done and sw then
              ctx.combatSim.swordColor = sw.color
            end
          end
          save.save_meta(ctx.meta)
          if ctx.state then save.save_run(ctx.state.saveSlot, ctx.state) end
          sync_cloud_now()
          posthog.capture("store_item_used", { item_id = it.id, type = it.type })
          audio.play("evolve"); notify(res == "bought" and ("Unlocked " .. it.name .. "!") or ("Equipped " .. it.name))
        else notify(res) end
      end })
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Done", { style = "gold", onClick = function() ctx.modal = nil end })
    end

  elseif m.type == "pack_checkout" then
    local pk = store_cat.find_pack(m.packId)
    if not pk then ctx.modal = { type = "store" }; return end
    draw_modal_title("TEBEX SECURE CHECKOUT", mx, my + 12, mw)
    ui_w.rect_bevel(mx + 90, my + 62, mw - 180, 126, { 0.06, 0.09, 0.16, 1 }, pk.color or P.gold, P.plumDark, pk.color or P.gold)
    hd.draw_pack_icon(pk, mx + mw / 2, my + 92, 13, ctx.bv.time)
    love.graphics.setColor(1, 0.96, 0.80); love.graphics.printf(pk.name, mx + 90, my + 118, mw - 180, "center")
    love.graphics.setColor(0.82, 0.88, 0.96); love.graphics.printf(pk.desc, mx + 90, my + 138, mw - 180, "center")
    love.graphics.setColor(pk.color or P.gold); love.graphics.printf(pk.price, mx + 90, my + 162, mw - 180, "center")
    love.graphics.setColor(P.inkSoft)
    love.graphics.printf(supabase.is_signed_in()
      and "Tebex securely processes payment. LongLast delivers rewards only after server verification."
      or "Sign in to your LongLast account before purchasing.", mx + 40, my + 202, mw - 80, "center")
    ui_w.button(ctx.ui, "pk_no", mx + 170, my + 266, 130, 34, "Back", { style = "parch", onClick = function() ctx.modal = { type = "store" }; ctx.storeTab = "pack"; audio.play("click") end })
    ui_w.button(ctx.ui, "pk_ok", mx + 340, my + 266, 160, 34, "Continue " .. pk.price, { style = "gold", onClick = function()
      if not supabase.is_signed_in() then notify("Sign in to your LongLast account first."); return end
      if ctx.checkoutBusy then return end
      ctx.checkoutBusy = true
      supabase.create_tebex_checkout(pk.id, function(res)
        ctx.checkoutBusy = false
        if not res or not res.ok then
          notify((res and res.error) or "Could not start Tebex checkout.")
          return
        end
        ctx.packOrder = {
          packId = pk.id,
          orderId = res.order_id,
          checkoutUrl = res.checkout_url,
          statusText = "Complete payment in Tebex, then select VERIFY PAYMENT.",
        }
        ctx.modal = { type = "pack_pending" }
        local opened = false
        if type(love) == "table" and love.system and love.system.openURL then
          local ok = pcall(love.system.openURL, res.checkout_url)
          opened = ok
        end
        if opened then notify("Tebex checkout opened. Rewards wait for payment verification.")
        else notify("Checkout is ready. Use OPEN TEBEX CHECKOUT in this window.") end
      end)
    end })

  elseif m.type == "pack_pending" then
    local order = ctx.packOrder or {}
    local pk = store_cat.find_pack(order.packId)
    if not pk or not order.orderId then ctx.modal = { type = "store" }; return end
    draw_modal_title("PAYMENT VERIFICATION", mx, my + 12, mw)
    ui_w.rect_bevel(mx + 90, my + 62, mw - 180, 126, { 0.06, 0.09, 0.16, 1 }, pk.color or P.gold, P.plumDark, pk.color or P.gold)
    hd.draw_pack_icon(pk, mx + mw / 2, my + 92, 13, ctx.bv.time)
    love.graphics.setColor(1, 0.96, 0.80); love.graphics.printf(pk.name, mx + 90, my + 118, mw - 180, "center")
    love.graphics.setColor(pk.color or P.gold); love.graphics.printf(pk.price, mx + 90, my + 142, mw - 180, "center")
    love.graphics.setColor(0.82, 0.88, 0.96); love.graphics.printf("Order " .. tostring(order.orderId):sub(1, 8) .. "…", mx + 90, my + 166, mw - 180, "center")
    love.graphics.setColor(P.inkSoft); love.graphics.printf(order.statusText or "Payment verification pending.", mx + 34, my + 204, mw - 68, "center")
    ui_w.button(ctx.ui, "pk_pending_back", mx + 90, my + 266, 150, 34, "Back to Store", { style = "parch", onClick = function() ctx.modal = { type = "store" }; ctx.storeTab = "pack" end })
    ui_w.button(ctx.ui, "pk_open_checkout", mx + 250, my + 266, 150, 34, "Open Tebex", { style = "sky", onClick = function()
      local url = tostring(order.checkoutUrl or "")
      if url:match("^https://checkout%.tebex%.io/") or url:match("^https://pay%.tebex%.io/") then
        if love.system and love.system.openURL then pcall(love.system.openURL, url) end
      else notify("Checkout URL is unavailable. Reopen the store and create a new checkout.") end
    end })
    ui_w.button(ctx.ui, "pk_verify", mx + 410, my + 266, 150, 34, "Verify Payment", { style = "gold", onClick = function()
      if ctx.checkoutBusy then return end
      ctx.checkoutBusy = true
      supabase.get_tebex_order_status(order.orderId, function(res)
        ctx.checkoutBusy = false
        if not res or not res.ok then
          order.statusText = (res and res.error) or "Could not check the payment status."
          notify(order.statusText)
          return
        end
        local st = tostring(res.order.status or "")
        if st == "fulfilled" then
          supabase.pull_snapshot(function(pr)
            if pr and pr.ok and pr.snapshot then
              apply_cloud_snapshot(pr.snapshot)
              ctx.packOrder = nil
              ctx.modal = { type = "store" }; ctx.storeTab = "pack"
              audio.play("jackpot")
              notify("Payment confirmed. " .. pk.name .. " rewards delivered!")
            else
              order.statusText = "Payment confirmed. Cloud balance refresh is pending. Verify again shortly."
              notify(order.statusText)
            end
          end)
        elseif st == "failed" or st == "cancelled" then
          order.statusText = "Payment did not complete. No rewards were issued."
          notify(order.statusText)
        elseif st == "refunded" or st == "disputed" or st == "review" then
          order.statusText = "Payment requires support review. No further rewards were issued."
          notify(order.statusText)
        else
          order.statusText = "Payment is not confirmed yet. Complete checkout and verify again."
          notify(order.statusText)
        end
      end)
    end })

  elseif m.type == "hero_forge" then
    local cur_emb = reconcile_embers()
    local d = ctx.heroDraft
    local stp = d.stats
    local used = (stp.hp or 0) + (stp.atk or 0) + (stp.arm or 0) + (stp.spd or 0)
    local left = custom_heroes.MAX_POINTS - used
    local is_edit = (d.id ~= nil)
    local forge_cost = custom_heroes.compute_cost({ element = d.element, stats = stp }, is_edit)
    draw_modal_title("HERO FORGE  ·  PTS " .. left .. "  ·  " .. cur_emb .. " EMB", mx, my + 8, mw)
    -- Live HD Character Preview Card matching HTML Hero Forge!
    local pcol = custom_heroes.COLORS[d.primaryIdx] or P.gold
    local scol = custom_heroes.COLORS[d.secondaryIdx] or P.sky
    local preview = custom_heroes.build_unit({ name = ctx.inputs.heroName, baseId = d.baseId, element = d.element, trait = d.trait, stats = stp }, 1, 1)
    local peff = units_mod.compute_effective_stats(preview, {})
    ui_w.rect_bevel(mx + 24, my + 34, mw - 48, 66, { 0.08, 0.11, 0.18, 1 }, pcol, scol, pcol)
    ui_w.rect_bevel(mx + 34, my + 41, 52, 52, { 0.05, 0.07, 0.12, 1 }, pcol, scol, pcol)
    local hsp = hd.get_sprite(d.baseId)
    if hsp then
      local sf = 48 / math.max(hsp.w, hsp.h)
      love.graphics.setColor(1, 1, 1)
      love.graphics.draw(hsp.img, hsp.quad, mx + 60 - hsp.w * sf / 2, my + 67 - hsp.h * sf / 2, 0, sf, sf)
    else
      local psp = sprites.get(d.baseId)
      local sf = 44 / math.max(psp:getWidth(), psp:getHeight())
      love.graphics.setColor(1, 1, 1)
      love.graphics.draw(psp, mx + 60 - psp:getWidth() * sf / 2, my + 67 - psp:getHeight() * sf / 2, 0, sf, sf)
    end
    love.graphics.setColor(pcol); love.graphics.print(d.crest or "*", mx + 76, my + 42)
    love.graphics.setColor(1.0, 0.96, 0.82); love.graphics.print((ctx.inputs.heroName ~= "" and ctx.inputs.heroName or "Unnamed Hero"), mx + 98, my + 41)
    love.graphics.setColor(0.80, 0.85, 0.92); love.graphics.print(d.baseId .. "  ·  " .. (d.element ~= "" and d.element or "steel") .. "  ·  " .. d.trait, mx + 98, my + 59)
    love.graphics.setColor(P.goldLight); love.graphics.print("HP " .. peff.maxHp .. "  ATK " .. peff.attack .. "  ARM " .. peff.armor .. "  SPD " .. string.format("%.2f", peff.attackSpeed), mx + 98, my + 77)

    ui_w.button(ctx.ui, "hf_name", mx + 24, my + 108, 220, 26, (ctx.inputs.heroName or "") .. (ctx.textFocus == "heroName" and "_" or ""), { active = ctx.textFocus == "heroName", style = "parch", onClick = function() set_text_focus("heroName") end })
    local cw_cls = math.floor((mw - 48 - (#custom_heroes.CLASSES - 1) * 4) / #custom_heroes.CLASSES)
    for i, c in ipairs(custom_heroes.CLASSES) do
      ui_w.button(ctx.ui, "hf_c_" .. c, mx + 24 + (i - 1) * (cw_cls + 4), my + 140, cw_cls, 24, c, { active = d.baseId == c, style = "parch", onClick = function() d.baseId = c; audio.play("click") end })
    end
    for i, e in ipairs(custom_heroes.ELEMENTS) do
      ui_w.button(ctx.ui, "hf_e_" .. i, mx + 24 + (i - 1) * 149, my + 170, 143, 22, e == "" and "Steel" or e, { active = d.element == e, style = "parch", onClick = function() d.element = e; audio.play("click") end })
    end
    local keys = { { "hp", "HP" }, { "atk", "ATK" }, { "arm", "ARM" }, { "spd", "SPD" } }
    for i, sk in ipairs(keys) do
      local sy = my + 200 + (i - 1) * 32
      love.graphics.setColor(P.ink); love.graphics.print(sk[2] .. ": " .. tostring(stp[sk[1]] or 0), mx + 24, sy + 5)
      ui_w.button(ctx.ui, "hf_d_" .. sk[1], mx + 106, sy, 32, 24, "-", { style = "parch", onClick = function() if (stp[sk[1]] or 0) > 0 then stp[sk[1]] = stp[sk[1]] - 1 end end })
      ui_w.button(ctx.ui, "hf_i_" .. sk[1], mx + 146, sy, 32, 24, "+", { style = "gold", onClick = function() if left > 0 then stp[sk[1]] = (stp[sk[1]] or 0) + 1 end end })
    end
    -- Trait, Dual-Aura Color & Crest Pickers!
    love.graphics.setColor(P.ink); love.graphics.print("Trait:", mx + 206, my + 204)
    for i, tr in ipairs(custom_heroes.TRAITS) do
      ui_w.button(ctx.ui, "hf_t_" .. tr, mx + 250 + ((i - 1) % 3) * 124, my + 200 + math.floor((i - 1) / 3) * 26, 118, 22, tr, { active = d.trait == tr, style = "parch", onClick = function() d.trait = tr end })
    end
    love.graphics.setColor(P.ink); love.graphics.print("Colors:", mx + 206, my + 266)
    for i, col in ipairs(custom_heroes.COLORS) do
      local cx_b = mx + 264 + (i - 1) * 34
      love.graphics.setColor(col)
      love.graphics.rectangle("fill", cx_b, my + 262, 26, 18)
      love.graphics.setColor(d.primaryIdx == i and P.gold or P.plumDark)
      love.graphics.setLineWidth(d.primaryIdx == i and 3 or 1); love.graphics.rectangle("line", cx_b, my + 262, 26, 18)
      ui_w.hitbox(ctx.ui, "hf_p_" .. i, cx_b, my + 262, 26, 18, function() d.secondaryIdx = d.primaryIdx; d.primaryIdx = i end)
    end
    love.graphics.setColor(P.ink); love.graphics.print("Crest:", mx + 206, my + 294)
    for i, cr in ipairs(custom_heroes.CRESTS) do
      ui_w.button(ctx.ui, "hf_cr_" .. i, mx + 264 + (i - 1) * 44, my + 290, 38, 22, cr, { active = d.crest == cr, style = "parch", onClick = function() d.crest = cr end })
    end
    ui_w.button(ctx.ui, "hf_save", mx + 24, my + mh - 44, 196, 32, (is_edit and "Re-Forge · " or "Forge · ") .. forge_cost .. " Emb", { style = (cur_emb >= forge_cost) and "gold" or "plum", onClick = function()
      local have = reconcile_embers()
      if have < forge_cost then
        notify("Need " .. forge_cost .. " Embers (have " .. have .. ").")
        audio.play("click")
        return
      end
      local ok, res = custom_heroes.save({ id = d.id, name = ctx.inputs.heroName, baseId = d.baseId, element = d.element, trait = d.trait, primaryIdx = d.primaryIdx, secondaryIdx = d.secondaryIdx, crest = d.crest, stats = stp })
      if ok then
        ctx.meta.embers = math.max(0, have - forge_cost)
        if ctx.account then ctx.account.embers = ctx.meta.embers; accounts.save(ctx.account) end
        save.save_meta(ctx.meta)
        sync_cloud_now()
        audio.play("evolve"); notify((is_edit and "Re-forged " or "Forged ") .. res.name .. " (-" .. forge_cost .. " Emb)!"); set_text_focus(nil)
        if ctx.state and ctx.screen == "prep" then
          local replaced_idx = nil
          if is_edit and ctx.state.units then
            for ui_i, eu in ipairs(ctx.state.units) do
              if eu.customHeroId == res.id then replaced_idx = ui_i; break end
            end
          end
          if replaced_idx then
            local old_u = ctx.state.units[replaced_idx]
            local cu = custom_heroes.build_unit(res, old_u.row or 0, old_u.col or 2)
            cu.benched = old_u.benched and true or false
            ctx.state.units[replaced_idx] = cu
            ctx.selectedUid = cu.uid
          else
            if #ctx.state.units >= 9 then
              notify("All 9 squad slots full! Remove or Replace a hero first.")
            else
              local fr, fc = find_free_deploy_cell((res.baseId == "arcanist" or res.baseId == "skirmisher") and 0 or 2)
              local cu = custom_heroes.build_unit(res, fr, fc); cu.benched = false
              ctx.state.units[#ctx.state.units + 1] = cu
              ensure_new_unit_active(cu)
              ctx.selectedUid = cu.uid
            end
          end
          ctx.stateSavedAt = os.time()
          save.save_run(ctx.state.saveSlot, ctx.state)
          sync_cloud_now()
        end
      else notify(res) end
    end })
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 32, "Close", { style = "parch", onClick = function() set_text_focus(nil); ctx.modal = nil end })

  elseif m.type == "replace_unit" then
    local target_uid = m.targetUid
    local target_u = nil
    if ctx.state and ctx.state.units then
      for _, u in ipairs(ctx.state.units) do if u.uid == target_uid then target_u = u; break end end
    end
    draw_modal_title("REPLACE HERO  ·  " .. (target_u and tostring(target_u.name) or "Slot"), mx, my + 8, mw)
    local opts = {}
    for _, h in ipairs(custom_heroes.load_all()) do
      opts[#opts + 1] = { hero = h, isStore = false, label = h.name, sub = "Custom · " .. tostring(h.baseId or "vanguard") .. " · " .. ((h.element and h.element ~= "") and h.element or "steel"), sprite = h.baseId or "vanguard" }
    end
    local acc = ctx.account or accounts.get_active()
    for _, sh in ipairs(store_cat.by_type("character")) do
      if accounts.owns(acc, sh.id) then
        opts[#opts + 1] = { hero = sh, isStore = true, label = sh.name, sub = "Store · " .. tostring(sh.unitId or "vanguard"), sprite = sh.sprite or sh.unitId or "vanguard" }
      end
    end
    if #opts == 0 then
      love.graphics.setColor(P.inkSoft)
      love.graphics.printf("No saved Custom or Store heroes yet.\nCreate one in Hero Forge or unlock one in Store!", mx + 40, my + 120, mw - 80, "center")
    else
      for i = 1, math.min(8, #opts) do
        local op = opts[i]
        local cx_o = mx + 24 + ((i - 1) % 2) * 300
        local cy_o = my + 56 + math.floor((i - 1) / 2) * 66
        ui_w.rect_bevel(cx_o, cy_o, 290, 56, { 0.09, 0.13, 0.22, 1 }, op.isStore and P.gold or P.sky, P.plumDark, op.isStore and P.gold or P.sky)
        local sp = hd.get_sprite(op.sprite)
        if sp then
          local sf = 42 / math.max(sp.w, sp.h)
          love.graphics.setColor(1, 1, 1)
          love.graphics.draw(sp.img, sp.quad, cx_o + 28 - sp.w * sf / 2, cy_o + 28 - sp.h * sf / 2, 0, sf, sf)
        end
        local function safe_trunc(s, max_ch)
          s = tostring(s or "")
          local out, i, n, len = {}, 1, 0, #s
          while i <= len and n < max_ch do
            local b = s:byte(i)
            local sz = (b < 0x80) and 1 or ((b >= 0xF0) and 4 or ((b >= 0xE0) and 3 or ((b >= 0xC0) and 2 or 1)))
            if i + sz - 1 > len then break end
            out[#out + 1] = s:sub(i, i + sz - 1)
            i = i + sz; n = n + 1
          end
          return (i <= len) and (table.concat(out) .. "..") or s
        end
        love.graphics.setColor(op.isStore and P.goldLight or P.sky)
        love.graphics.print(safe_trunc(op.label, 19), cx_o + 54, cy_o + 10)
        love.graphics.setColor(0.80, 0.86, 0.94)
        love.graphics.print(safe_trunc(op.sub, 24), cx_o + 54, cy_o + 30)
        ui_w.button(ctx.ui, "rep_pick_" .. i, cx_o + 210, cy_o + 14, 72, 28, "Use", { style = "gold", onClick = function()
          local ok, res = replace_unit_with_hero(target_uid, op.hero, op.isStore)
          if ok then audio.play("evolve"); notify("Replaced with " .. res.name .. "!"); ctx.modal = nil else notify(res) end
        end })
      end
    end
    ui_w.button(ctx.ui, "rep_forge", mx + 24, my + mh - 44, 150, 32, "Open Hero Forge", { style = "sky", onClick = function() ctx.modal = { type = "hero_forge" }; pull_cloud_now(false); audio.play("click") end })
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 32, "Cancel", { style = "parch", onClick = function() ctx.modal = nil end })

  elseif m.type == "world_map" then
    local prog = ctx.state and ctx.state.arenaMap or arena_maps.create_progress("ancient_forest")
    if ctx.state then ctx.state.arenaMap = prog end
    prog.cleared = prog.cleared or {}
    prog.available = prog.available or {}
    prog.completedArenas = prog.completedArenas or {}
    local amap = arena_maps.MAPS[prog.biomeId] or arena_maps.MAPS.ancient_forest
    local next_biome = arena_maps.next_biome(prog.biomeId)
    local arena_done = arena_maps.is_arena_cleared(prog)
    local cleared_count = 0
    for _, n in ipairs(amap.nodes) do if prog.cleared[n.id] then cleared_count = cleared_count + 1 end end
    local pct_done = math.floor((cleared_count / math.max(1, #amap.nodes)) * 100 + 0.5)

    local sel_node = ctx.selMapNodeId and arena_maps.get_node(prog.biomeId, ctx.selMapNodeId) or nil
    if not sel_node then
      sel_node = (prog.available[1] and arena_maps.get_node(prog.biomeId, prog.available[1]))
        or (prog.currentNodeId and arena_maps.get_node(prog.biomeId, prog.currentNodeId))
        or amap.nodes[1]
      ctx.selMapNodeId = sel_node.id
    end

    draw_modal_title(amap.name .. "  ·  " .. cleared_count .. "/" .. #amap.nodes .. " (" .. pct_done .. "%)", mx, my + 6, mw)
    -- Interactive 8-Realm progress bar across top
    for i, bid in ipairs(arena_maps.ARENA_ORDER) do
      local rm = arena_maps.MAPS[bid]
      local rx = mx + 24 + (i - 1) * 74
      local done = prog.completedArenas[bid]
      local act = (bid == prog.biomeId)
      local can_jump = (ctx.state ~= nil) and (act or done or i == 1)
      ui_w.rect_bevel(rx, my + 30, 70, 18, act and P.gold or done and { 0.18, 0.45, 0.28, 1 } or { 0.14, 0.18, 0.28, 1 }, act and P.goldLight or P.plumDark, P.plumDark, P.plumDark)
      love.graphics.setColor(act and P.ink or P.textLight)
      love.graphics.printf((done and "*" or "") .. (rm and rm.short or bid):sub(1, 6), rx, my + 33, 70, "center")
      if can_jump and not act then
        ui_w.hitbox(ctx.ui, "wmr_" .. bid, rx, my + 30, 70, 18, function()
          local has_prog = prog.cleared and next(prog.cleared) ~= nil
          local cur_done = arena_maps.is_arena_cleared(prog)
          if has_prog and not cur_done and not done then
            notify("Clear current arena boss before switching realms!")
            audio.play("click")
            return
          end
          local saved_done = prog.completedArenas
          ctx.state.arenaProgressByBiome = ctx.state.arenaProgressByBiome or {}
          ctx.state.arenaProgressByBiome[prog.biomeId] = prog
          local next_prog = ctx.state.arenaProgressByBiome[bid] or arena_maps.create_progress(bid)
          next_prog.completedArenas = saved_done
          ctx.state.preferredBiome = bid
          ctx.state.arenaMap = next_prog
          ctx.state.activeMapNodeId = nil
          ctx.state.activeMapWave = nil
          ctx.stateSavedAt = os.time()
          ctx.selMapNodeId = next_prog.available[1] or next_prog.currentNodeId
          save.save_run(ctx.state.saveSlot, ctx.state)
          sync_cloud_now()
          audio.play("click")
          notify("Entered " .. (rm and rm.name or bid) .. "!")
        end)
      end
    end
    local map_x, map_y, map_w, map_h = mx + 24, my + 52, mw - 48, mh - 140
    local bg = hd.get_bg(prog.biomeId)
    if bg then
      hd.draw_cover(bg, map_x, map_y, map_w, map_h, 1.0)
      -- Subtle neutral vignette for crisp node contrast (ZERO blue wash!)
      love.graphics.setColor(0, 0, 0, 0.14)
      love.graphics.rectangle("fill", map_x, map_y, map_w, map_h)
    else
      love.graphics.setColor(0.20, 0.18, 0.14)
      love.graphics.rectangle("fill", map_x, map_y, map_w, map_h)
    end
    -- Ornate golden Compass Rose & pulsing beacon rings on World Map!
    local comp_x, comp_y = map_x + map_w - 38, map_y + 38
    love.graphics.setColor(0.06, 0.08, 0.14, 0.72); love.graphics.circle("fill", comp_x, comp_y, 22)
    love.graphics.setColor(P.gold); love.graphics.setLineWidth(1.5); love.graphics.circle("line", comp_x, comp_y, 22)
    love.graphics.polygon("fill", comp_x, comp_y - 18, comp_x + 5, comp_y, comp_x, comp_y + 18, comp_x - 5, comp_y)
    love.graphics.polygon("fill", comp_x - 18, comp_y, comp_x, comp_y - 4, comp_x + 18, comp_y, comp_x, comp_y + 4)
    love.graphics.setColor(P.goldLight); love.graphics.printf("N", comp_x - 6, comp_y - 29, 12, "center")
    -- Open serpentine route paths using biome-matched color & soft glow halo (NO black border!)
    local ma = amap.accent or { 0.29, 0.87, 0.50 }
    for _, n in ipairs(amap.nodes) do
      local nx, ny = map_x + (n.x / 100) * map_w, map_y + (n.y / 100) * map_h
      for _, nid in ipairs(n.next or {}) do
        local tn = arena_maps.get_node(prog.biomeId, nid)
        if tn then
          local tx, ty = map_x + (tn.x / 100) * map_w, map_y + (tn.y / 100) * map_h
          local both_done = prog.cleared[n.id] and prog.cleared[nid]
          local active_road = (prog.currentNodeId == n.id or prog.cleared[n.id]) and has(prog.available, nid)
          love.graphics.setColor(ma[1], ma[2], ma[3], both_done and 0.42 or active_road and 0.48 or 0.24)
          love.graphics.setLineWidth(6.5); love.graphics.line(nx, ny, tx, ty)
          if both_done then
            love.graphics.setColor(0.53, 0.94, 0.67, 0.96)
          elseif active_road then
            love.graphics.setColor(1.0, 0.94, 0.54, 0.98)
          else
            love.graphics.setColor(ma[1], ma[2], ma[3], 0.72)
          end
          love.graphics.setLineWidth(active_road and 3.2 or 2.6); love.graphics.line(nx, ny, tx, ty)
        end
      end
    end

    local function activate_map_node(n)
      if not ctx.state then notify("Start a run first!"); return end
      local is_av = has(prog.available, n.id)
      local is_cl = prog.cleared[n.id]
      if not is_av then notify(is_cl and "Already cleared!" or "Clear previous node first!"); return end
      if n.type == "shrine" then
        for _, u in ipairs(ctx.state.units) do
          u.bonusStats.maxHp = (u.bonusStats.maxHp or 0) + 15
          u.currentHp = units_mod.compute_effective_stats(u, ctx.state.relics).maxHp
        end
        economy.add_bandages(ctx.state.economy, 1)
        ctx.meta.bandagesCollected = (ctx.meta.bandagesCollected or 0) + 1
        ctx.meta.discoveredBandage = true; save.save_meta(ctx.meta)
        arena_maps.mark_cleared(prog, n.id)
        ctx.selMapNodeId = prog.available[1] or n.id
        save.save_run(ctx.state.saveSlot, ctx.state)
        audio.play("heal"); notify("Shrine: Full Heal +15 HP & +1 Bandage!")
      elseif n.type == "treasure" then
        ctx.state.economy.gold = ctx.state.economy.gold + 55
        ctx.state.economy.wildTokens = (ctx.state.economy.wildTokens or 0) + 1
        ctx.state.economy.essence = (ctx.state.economy.essence or 0) + 1
        economy.add_bandages(ctx.state.economy, 2)
        ctx.meta.bandagesCollected = (ctx.meta.bandagesCollected or 0) + 2
        ctx.meta.discoveredBandage = true; save.save_meta(ctx.meta)
        arena_maps.mark_cleared(prog, n.id)
        ctx.selMapNodeId = prog.available[1] or n.id
        save.save_run(ctx.state.saveSlot, ctx.state)
        audio.play("chest"); notify("Treasure: +55g, +1 Wild, +1E & +2 Bandages!")
      elseif n.type == "shop" then
        arena_maps.mark_cleared(prog, n.id)
        local rsvc = rng_mod.RngService.restore(ctx.state.rngSnap)
        ctx.state.shopState = rewards.generate_shop_offers(ctx.state, rsvc:stream("rewards"), { extraSlot = has(ctx.meta.unlocks, "shop_slot"), discountMult = has(ctx.meta.unlocks, "shop_discount") and 0.85 or 1.0 })
        ctx.state.rngSnap = rsvc:snapshot()
        save.save_run(ctx.state.saveSlot, ctx.state)
        ctx.modal = { type = "shop", returnToMap = true }
      else
        -- Mark cleared ONLY when you WIN combat (not before!)
        local wdef = arena_maps.build_wave(prog.biomeId, n.id)
        ctx.state.preferredBiome = prog.biomeId
        ctx.state.activeMapNodeId = n.id
        ctx.state.activeMapWave = wdef
        ctx.state.wave = wdef.wave
        ctx.stateSavedAt = os.time()
        ctx.modal = nil
        local active_sq = get_active_units()
        dedupe_unit_positions(active_sq)
        ctx.combatSim = run_mgr.create_combat(ctx.state, ctx.meta, { activeUnits = active_sq })
        ctx.combatAccum = 0
        save.save_run(ctx.state.saveSlot, ctx.state)
        ctx.screen = "combat"
        audio.set_track(wdef.isBoss and "boss" or "combat")
        audio.play(wdef.isBoss and "boss" or "click")
        notify(n.name .. " — Engaging!", 1.8)
      end
    end

    for _, n in ipairs(amap.nodes) do
      local nx, ny = map_x + (n.x / 100) * map_w, map_y + (n.y / 100) * map_h
      local is_av = has(prog.available, n.id)
      local is_cl = prog.cleared[n.id]
      local is_sel = (sel_node.id == n.id)
      local is_cur = (prog.currentNodeId == n.id)
      local col = arena_maps.NODE_COLORS[n.type] or P.gold
      if is_av and not is_cl then
        local pulse_r = 16 + math.sin(ctx.bv.time * 5 + nx * 0.05) * 4
        love.graphics.setColor(col[1], col[2], col[3], 0.45)
        love.graphics.setLineWidth(2); love.graphics.circle("line", nx, ny, pulse_r)
      end
      if is_sel then
        love.graphics.setColor(P.goldLight)
        love.graphics.setLineWidth(2.5); love.graphics.circle("line", nx, ny, 20)
      end
      love.graphics.setColor(is_cl and { 0.2, 0.7, 0.35 } or is_av and col or { 0.35, 0.38, 0.45 })
      love.graphics.circle("fill", nx, ny, (n.type == "boss" or is_av) and 13 or 10)
      love.graphics.setColor(is_cur and P.sky or { 0.08, 0.06, 0.08 })
      love.graphics.setLineWidth(is_cur and 3 or 2); love.graphics.circle("line", nx, ny, (n.type == "boss" or is_av) and 13 or 10)
      love.graphics.setColor(0.08, 0.06, 0.08); love.graphics.printf(n.type:sub(1, 1):upper(), nx - 8, ny - 6, 16, "center")
      love.graphics.setColor(0, 0, 0, 0.85); love.graphics.printf(n.name:sub(1, 12), nx - 47, ny + 14, 96, "center")
      love.graphics.setColor(is_av and P.goldLight or { 0.92, 0.90, 0.84 }); love.graphics.printf(n.name:sub(1, 12), nx - 48, ny + 13, 96, "center")
      ui_w.hitbox(ctx.ui, "mn_" .. n.id, nx - 18, ny - 18, 36, 36, function()
        if ctx.selMapNodeId == n.id and is_av then
          activate_map_node(n)
        else
          ctx.selMapNodeId = n.id
          audio.play("click")
        end
      end)
    end

    -- Bottom Inspector Bar with Node Details + Action Button + Next Realm
    local iy = my + mh - 80
    ui_w.rect_bevel(mx + 24, iy, mw - 48, 66, { 0.08, 0.12, 0.22, 0.96 }, P.gold, P.plumDark, P.plumDark)
    local s_av = has(prog.available, sel_node.id)
    local s_cl = prog.cleared[sel_node.id]
    local s_col = arena_maps.NODE_COLORS[sel_node.type] or P.gold
    love.graphics.setColor(s_col)
    love.graphics.print(string.upper(sel_node.type) .. (s_cl and "  ·  CLEARED" or s_av and "  ·  READY" or "  ·  LOCKED") .. "   [" .. amap.rule .. "]", mx + 36, iy + 8)
    love.graphics.setColor(P.goldLight)
    love.graphics.print(sel_node.name .. "   —   " .. tostring(sel_node.reward or ""), mx + 36, iy + 27)
    love.graphics.setColor(0.75, 0.82, 0.92)
    love.graphics.print("Tap node to inspect · Tap ready node again (or button) to enter", mx + 36, iy + 46)

    if arena_done and next_biome and ctx.state then
      local nrm = arena_maps.MAPS[next_biome]
      ui_w.button(ctx.ui, "wm_next", mx + mw - 274, iy + 18, 152, 30, "NEXT: " .. string.upper(nrm and nrm.short or next_biome), { style = "gold", onClick = function()
        local done = prog.completedArenas or {}
        done[prog.biomeId] = true
        ctx.state.preferredBiome = next_biome
        ctx.state.arenaMap = arena_maps.create_progress(next_biome)
        ctx.state.arenaMap.completedArenas = done
        ctx.state.activeMapNodeId = nil
        ctx.state.activeMapWave = nil
        ctx.stateSavedAt = os.time()
        ctx.state.economy.gold = ctx.state.economy.gold + 40
        local new_emb = math.max(0, math.floor(tonumber(ctx.meta.embers) or 0)) + 25
        ctx.meta.embers = new_emb
        if ctx.account then ctx.account.embers = new_emb; accounts.save(ctx.account) end
        save.save_meta(ctx.meta)
        ctx.selMapNodeId = ctx.state.arenaMap.available[1]
        save.save_run(ctx.state.saveSlot, ctx.state)
        sync_cloud_now()
        audio.play("jackpot"); notify("Entered " .. (nrm and nrm.name or next_biome) .. "! +40g · +25 Emb")
      end })
    else
      local cta = s_cl and "CLEARED" or (not s_av and "LOCKED") or (sel_node.type == "shrine" and "REST & HEAL") or (sel_node.type == "treasure" and "OPEN CHEST") or (sel_node.type == "shop" and "ENTER SHOP") or (sel_node.type == "boss" and "BOSS FIGHT") or "FIGHT"
      ui_w.button(ctx.ui, "wm_go", mx + mw - 258, iy + 18, 132, 30, cta, { style = s_av and "gold" or "plum", disabled = not s_av, onClick = function() activate_map_node(sel_node) end })
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 118, iy + 18, 84, 30, "Close", { style = "parch", onClick = function() ctx.modal = nil end })

  elseif m.type == "legal" then
    draw_modal_title("LongLast  ·  INFO & LEGAL", mx, my + 8, mw)
    for i, t in ipairs(legal_data.TABS) do
      ui_w.button(ctx.ui, "lgt_" .. t.id, mx + 24 + (i - 1) * 118, my + 38, 112, 26, t.label, { active = ctx.legalTab == t.id, style = "parch", onClick = function() ctx.legalTab = t.id; set_text_focus(nil) end })
    end
    if ctx.legalTab == "report" then
      love.graphics.setColor(P.ink); love.graphics.print("Describe bug or feedback (tap box & type):", mx + 24, my + 82)
      ui_w.button(ctx.ui, "in_bug", mx + 24, my + 106, mw - 48, 36, (ctx.inputs.bugText ~= "" and ctx.inputs.bugText or "Tap to type...") .. (ctx.textFocus == "bugText" and "_" or ""), { active = ctx.textFocus == "bugText", style = "parch", onClick = function() set_text_focus("bugText") end })
      ui_w.button(ctx.ui, "btn_bug", mx + 24, my + 156, 180, 32, ctx.bugSending and "Sending..." or "Send Report", { style = "gold", disabled = ctx.bugSending, onClick = function()
        local txt = tostring(ctx.inputs.bugText or "")
        local ok, res = accounts.save_bug_report(txt)
        if not ok then notify(res); return end
        set_text_focus(nil)
        if supabase.is_signed_in() then
          ctx.bugSending = true
          ctx.bugStatus = "Sending report to server..."
          local diag = {
            version = sb_cfg and sb_cfg.app_version or "1.0.1",
            screen = ctx.screen,
            wave = ctx.state and ctx.state.wave or 0,
            biome = (ctx.state and ctx.state.arenaMap and ctx.state.arenaMap.biomeId) or (ctx.state and ctx.state.preferredBiome) or "",
          }
          supabase.submit_bug_report(txt, diag, function(sr)
            ctx.bugSending = false
            if sr and sr.ok then
              ctx.inputs.bugText = ""
              ctx.bugStatus = "Report sent to server!"
              notify("Report sent to server!")
            else
              ctx.bugStatus = "Saved locally. Server error: " .. tostring((sr and sr.error) or "offline")
              notify(ctx.bugStatus)
            end
          end)
        else
          ctx.inputs.bugText = ""
          ctx.bugStatus = "Saved locally (#" .. res .. "). Sign in to send to server."
          notify(ctx.bugStatus)
        end
      end })
      love.graphics.setColor(P.inkSoft); love.graphics.print("Saved local reports: " .. accounts.bug_report_count(), mx + 24, my + 206)
      if ctx.bugStatus then
        love.graphics.setColor(ctx.bugStatus:find("sent") and P.jade or P.crimson)
        love.graphics.printf(ctx.bugStatus, mx + 24, my + 230, mw - 48, "left")
      end
    else
      local lines = legal_data.TEXT[ctx.legalTab] or legal_data.TEXT.about
      love.graphics.setColor(P.ink)
      love.graphics.printf(table.concat(lines, "\n\n"), mx + 24, my + 78, mw - 48, "left")
    end
    ui_w.button(ctx.ui, "m_close", mx + mw - 120, my + mh - 44, 96, 30, "Close", { style = "gold", onClick = function() set_text_focus(nil); ctx.modal = nil end })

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

function M.draw(mx, my, fx, fy, fw, fh)
  fx, fy, fw, fh = fx or 0, fy or 0, fw or VW, fh or VH
  ui_w.begin_frame(ctx.ui, mx, my)
  love.graphics.clear(P.bgOuter[1], P.bgOuter[2], P.bgOuter[3], 1)

  if ctx.screen == "splash" then
    local cov = hd.get_splash() or hd.get_cover()
    if cov then hd.draw_cover_animated(cov, fx, fy, fw, fh, ctx.bv.time, 1.0); hd.draw_splash_fx(ctx.bv.time, fx, fy, fw, fh)
    else love.graphics.setColor(P.plumDark); love.graphics.rectangle("fill", fx, fy, fw, fh) end
    -- Light subtle dusk scrim so yellow-orange LongLast pops cleanly without dimming the hero-vs-opponent clash!
    love.graphics.setColor(0.05, 0.04, 0.07, 0.16); love.graphics.rectangle("fill", fx, fy, fw, fh)
    hd.draw_longlast_logo(0, 96, VW, ctx.bv.time, "splash")
    local prog = hd.get_load_progress()
    ui_w.rect_bevel(VW / 2 - 150, 456, 300, 14, P.plumDark, P.parch, P.parch, P.parch)
    love.graphics.setColor(P.gold); love.graphics.rectangle("fill", VW / 2 - 148, 458, 296 * math.max(0.08, prog), 10)
    love.graphics.setColor(0.98, 0.94, 0.80, 0.95); love.graphics.printf(prog < 1 and ("LOADING " .. math.floor(prog * 100) .. "%") or "TAP TO START", 0, 478, VW, "center")
    ui_w.hitbox(ctx.ui, "splash_skip", fx, fy, fw, fh, function()
      if hd.is_ready() then ctx.screen = supabase.is_auth_gate_done() and "menu" or "auth"; audio.set_track("menu"); audio.apply_volume() end
    end)
    return
  end

  if ctx.screen == "auth" then
    local cov = hd.get_splash() or hd.get_cover()
    if cov then hd.draw_fill(cov, fx, fy, fw, fh, 1.0)
    else love.graphics.setColor(P.plumDark); love.graphics.rectangle("fill", fx, fy, fw, fh) end
    love.graphics.setColor(0.03, 0.05, 0.10, 0.72); love.graphics.rectangle("fill", fx, fy, fw, fh)
    local is_up = (ctx.cloudGateTab == "signup")
    local typing = (ctx.textFocus ~= nil)
    local has_msg = (ctx.cloudMsg ~= nil and #tostring(ctx.cloudMsg) > 0)
    -- When typing on mobile, compact & lift card into top safe zone so OS keyboard NEVER covers fields or buttons!
    local msg_h = has_msg and (typing and 30 or 40) or 0
    local cw = typing and 468 or 432
    local row_h = typing and 26 or 28
    local row_gap = typing and 30 or 36
    local ch
    if typing then
      ch = (is_up and 204 or 174) + msg_h
    else
      ch = (is_up and 322 or 286) + msg_h
    end
    local cx = (VW - cw) / 2
    local cy = typing and 6 or (VH - ch) / 2
    ui_w.rect_bevel(cx, cy, cw, ch, { 0.06, 0.09, 0.15, 0.96 }, P.gold, P.plumDark, P.gold)
    love.graphics.setColor(P.gold); love.graphics.printf("LONGLAST", cx, cy + (typing and 8 or 16), cw, "center")
    -- Floating KB toggle chip in top-right of auth card
    ui_w.button(ctx.ui, "au_fkb", cx + cw - 86, cy + (typing and 5 or 10), 74, typing and 22 or 24, ctx.floatKb and "Sys KB" or "Float KB", { active = ctx.floatKb, style = "sky", onClick = function()
      ctx.floatKb = not ctx.floatKb
      if not ctx.textFocus then set_text_focus(is_up and "cloudUser" or "cloudEmail")
      elseif type(love) == "table" and love.keyboard and love.keyboard.setTextInput then pcall(love.keyboard.setTextInput, not ctx.floatKb) end
      audio.play("click")
    end })

    local tab_y = cy + (typing and 30 or 44)
    local tab_w = (cw - 52) / 2
    ui_w.button(ctx.ui, "au_tin", cx + 22, tab_y, tab_w, typing and 24 or 28, "Sign In", { active = not is_up, style = "parch", onClick = function() ctx.cloudGateTab = "signin"; ctx.cloudMsg = nil; audio.play("click") end })
    ui_w.button(ctx.ui, "au_tup", cx + 30 + tab_w, tab_y, tab_w, typing and 24 or 28, "Sign Up", { active = is_up, style = "parch", onClick = function() ctx.cloudGateTab = "signup"; ctx.cloudMsg = nil; audio.play("click") end })
    local yy = tab_y + (typing and 30 or 40)
    if has_msg then
      love.graphics.setColor(ctx.cloudMsgOk and P.jade or P.crimson)
      love.graphics.printf(tostring(ctx.cloudMsg), cx + 18, yy, cw - 36, "center")
      yy = yy + msg_h + 2
    end
    local fld_x, fld_w = cx + 102, cw - 124
    if is_up then
      love.graphics.setColor(0.76, 0.82, 0.90); love.graphics.print("Username:", cx + 22, yy + 5)
      ui_w.button(ctx.ui, "au_user", fld_x, yy, fld_w, row_h, (ctx.inputs.cloudUser or "") .. (ctx.textFocus == "cloudUser" and "_" or ""), { active = ctx.textFocus == "cloudUser", style = "parch", onClick = function() set_text_focus("cloudUser") end })
      yy = yy + row_gap
    end
    love.graphics.setColor(0.76, 0.82, 0.90); love.graphics.print("Email:", cx + 22, yy + 5)
    ui_w.button(ctx.ui, "au_email", fld_x, yy, fld_w, row_h, (ctx.inputs.cloudEmail or "") .. (ctx.textFocus == "cloudEmail" and "_" or ""), { active = ctx.textFocus == "cloudEmail", style = "parch", onClick = function() set_text_focus("cloudEmail") end })
    yy = yy + row_gap
    love.graphics.setColor(0.76, 0.82, 0.90); love.graphics.print("Password:", cx + 22, yy + 5)
    local pval = ctx.showPass and (ctx.inputs.cloudPass or "") or string.rep("*", #(ctx.inputs.cloudPass or ""))
    ui_w.button(ctx.ui, "au_pass", fld_x, yy, fld_w - 58, row_h, pval .. (ctx.textFocus == "cloudPass" and "_" or ""), { active = ctx.textFocus == "cloudPass", style = "parch", onClick = function() set_text_focus("cloudPass") end })
    ui_w.button(ctx.ui, "au_showpw", fld_x + fld_w - 54, yy, 54, row_h, ctx.showPass and "Hide" or "Show", { active = ctx.showPass, style = "parch", onClick = function() ctx.showPass = not ctx.showPass; audio.play("click") end })
    yy = yy + (typing and 32 or 44)
    local busy = supabase.is_busy()
    local sub_w = typing and (cw - 178) or (cw - 44)
    ui_w.button(ctx.ui, "au_sub", cx + 22, yy, sub_w, typing and 30 or 38, busy and "PLEASE WAIT..." or (is_up and "SIGN UP" or "SIGN IN"), { style = "gold", onClick = function()
      if supabase.is_busy() then return end
      set_text_focus(nil)
      ctx.cloudMsg = is_up and "Signing up..." or "Signing in..."; ctx.cloudMsgOk = true
      if is_up then
        supabase.sign_up(ctx.inputs.cloudEmail, ctx.inputs.cloudPass, ctx.inputs.cloudUser, function(r)
          if not r.ok then ctx.cloudMsg = r.error or "Sign up failed."; ctx.cloudMsgOk = false; return end
          if r.needsConfirmation then ctx.cloudMsg = r.message; ctx.cloudMsgOk = true; ctx.cloudGateTab = "signin"; return end
          -- Preserve Guest username if none typed & auto-sync ALL local Guest progress safely!
          local un = tostring(ctx.inputs.cloudUser or ""):gsub("^%s+", ""):gsub("%s+$", "")
          if #un > 0 and ctx.account then ctx.account.username = un:sub(1, 18); pcall(accounts.save, ctx.account) end
          local ok_s, snap = pcall(build_cloud_snapshot)
          if ok_s and snap then pcall(supabase.push_snapshot, snap, nil) end
          notify("Account created & progress synced!"); ctx.screen = "menu"; audio.play("evolve")
        end)
      else
        supabase.sign_in(ctx.inputs.cloudEmail, ctx.inputs.cloudPass, function(r)
          if not r.ok then ctx.cloudMsg = r.error or "Sign in failed."; ctx.cloudMsgOk = false; return end
          supabase.pull_snapshot(function(pr)
            if not pr.ok then
              ctx.cloudMsg = "Signed in, cloud fetch failed: " .. (pr.error or "offline")
              ctx.cloudMsgOk = false
              return
            end
            if pr.exists then pcall(apply_cloud_snapshot, pr.snapshot); notify("Cloud progress restored!")
            else
              local ok_s, snap = pcall(build_cloud_snapshot)
              if ok_s and snap then pcall(supabase.push_snapshot, snap, nil) end
              notify("Signed in & synced!")
            end
            ctx.screen = "menu"; audio.play("evolve")
          end)
        end)
      end
    end })
    if typing then
      ui_w.button(ctx.ui, "au_prev", cx + 28 + sub_w, yy, 42, 30, "<", { style = "parch", onClick = function() step_auth_focus(-1) end })
      ui_w.button(ctx.ui, "au_next", cx + 74 + sub_w, yy, 42, 30, ">", { style = "sky", onClick = function() step_auth_focus(1) end })
      ui_w.button(ctx.ui, "au_done", cx + 120 + sub_w, yy, 38, 30, "OK", { style = "parch", onClick = function() set_text_focus(nil) end })
    else
      ui_w.button(ctx.ui, "au_guest", cx + 22, cy + ch - 44, cw - 44, 30, "Play Offline / Guest", { style = "parch", onClick = function()
        set_text_focus(nil)
        supabase.mark_auth_gate_done("guest")
        ctx.screen = "menu"; audio.play("click")
      end })
    end
    draw_floating_kb(fx, fy, fw, fh)
    return
  end

  if ctx.screen == "menu" or ctx.screen == "results" then
    local th = store_cat.get_theme(ctx.account and ctx.account.equippedTheme)
    local cov = hd.get_cover()
    if cov then
      -- Draw spotless homepage key art edge-to-edge (all 4 corners + PLAY > uncropped!) + subtle character animations
      hd.draw_fill(cov, fx, fy, fw, fh, 1.0)
      hd.draw_cover_fx(ctx.bv.time, fx, fy, fw, fh)
    else
      battle_view.draw(ctx.bv, ctx.ui, fx, fy, fw, fh, { mode = "title", units = ctx.previewUnits, waveDef = director.get_wave_def(4, "campaign"), biomeId = "ancient_forest" })
    end
    love.graphics.setColor(0, 0, 0, ctx.screen == "results" and 0.48 or 0.04)
    love.graphics.rectangle("fill", fx, fy, fw, fh)

    if ctx.screen == "results" then
      if not ctx.state then ctx.screen = "menu"; return end
      ui_w.parch_panel(VW / 2 - 220, 76, 440, 380, true)
      love.graphics.setColor(ctx.state.result == "victory" and P.gold or P.crimson)
      love.graphics.printf(ctx.state.result == "victory" and "VICTORY" or "DEFEAT", 0, 96, VW, "center")
      love.graphics.setColor(P.ink); love.graphics.printf(ctx.state.resultReason or "", VW / 2 - 200, 134, 400, "center")
      love.graphics.printf("Wave: " .. ctx.state.wave .. "   Spins: " .. ctx.state.stats.spins .. "   Matches: " .. ctx.state.stats.matches, VW / 2 - 200, 174, 400, "center")
      if ctx.state.result == "victory" and not ctx.state.endless then
        ui_w.button(ctx.ui, "res_end", VW / 2 - 120, 224, 240, 38, "INFINITE MODE", { style = "crimson", onClick = function() ctx.state.endless = true; ctx.state.wave = 13; ctx.state.lives = math.max(1, ctx.state.lives); ctx.screen = "prep" end })
      end
      ui_w.button(ctx.ui, "res_ag", VW / 2 - 120, 276, 240, 38, "PLAY AGAIN", { style = "gold", onClick = start_new_run })
      ui_w.button(ctx.ui, "res_mn", VW / 2 - 120, 328, 240, 34, "MAIN MENU", { style = "parch", onClick = function() ctx.screen = "menu" end })
    else
      -- Unified top-bar geometry: 25-30% smaller Account, Ember pill & Settings with generous gap & ZERO overlapping rims!
      local hdr_h = math.max(30, math.floor(fh * 0.064))
      local hdr_y = fy + math.floor(fh * 0.012)
      local hdr_pad = math.max(6, math.floor(fh * 0.014))
      local hdr_gap = math.max(10, math.floor(hdr_h * 0.34))

      -- Top-left LIVE Account button (exact square hdr_h x hdr_h)
      local acc = ctx.account or accounts.get_active()
      local fcols = {
        { 0.90, 0.72, 0.28 }, { 0.22, 0.80, 0.98 }, { 0.94, 0.32, 0.36 },
        { 0.30, 0.86, 0.50 }, { 0.74, 0.48, 0.98 }, { 0.82, 0.86, 0.92 },
      }
      local afc = fcols[acc.frameColor or 1] or th.accent
      local acc_x = fx + hdr_pad
      love.graphics.setColor(0, 0, 0, 0.58)
      love.graphics.rectangle("fill", acc_x - 1, hdr_y - 1, hdr_h + 2, hdr_h + 2, 5, 5)
      ui_w.rect_bevel(acc_x, hdr_y, hdr_h, hdr_h, { 0.06, 0.09, 0.14, 0.98 }, afc, P.plumDark, afc)
      do
        local av_sp = hd.get_avatar(acc.avatar)
        if av_sp then
          local af = (hdr_h - 8) / math.max(av_sp.w, av_sp.h)
          love.graphics.setColor(1, 1, 1)
          love.graphics.draw(av_sp.img, av_sp.quad, acc_x + hdr_h / 2 - av_sp.w * af / 2, hdr_y + hdr_h / 2 - av_sp.h * af / 2, 0, af, af)
        end
      end
      ui_w.hitbox(ctx.ui, "t_acc", acc_x, hdr_y, hdr_h, hdr_h, function() ctx.accTab = "hub"; ctx.modal = { type = "account" }; pull_cloud_now(false); audio.play("click") end)

      -- Top-right Settings button (exact square hdr_h x hdr_h matching Account!)
      local set_x = fx + fw - hdr_pad - hdr_h
      love.graphics.setColor(0, 0, 0, 0.58)
      love.graphics.rectangle("fill", set_x - 1, hdr_y - 1, hdr_h + 2, hdr_h + 2, 5, 5)
      ui_w.rect_bevel(set_x, hdr_y, hdr_h, hdr_h, { 0.06, 0.09, 0.14, 0.98 }, P.gold, P.plumDark, P.gold)
      hd.draw_gear_icon(set_x + hdr_h / 2, hdr_y + hdr_h / 2, hdr_h * 0.31, { 1.0, 0.92, 0.68, 1 })
      ui_w.hitbox(ctx.ui, "t_set", set_x, hdr_y, hdr_h, hdr_h, function() ctx.modal = { type = "settings" }; audio.play("click") end)

      -- Top-right LIVE Ember capsule pill (exact same height hdr_h, clear gap left of Settings!)
      do
        local live_emb = math.max(0, math.floor(tonumber(ctx.meta.embers) or 0))
        if ctx.account then ctx.account.embers = live_emb end
        local ew = math.floor(hdr_h * 3.15)
        local ex = set_x - hdr_gap - ew
        hd.draw_ember_pill(ex, hdr_y, ew, hdr_h, live_emb, ctx.bv.time)
        ui_w.hitbox(ctx.ui, "t_emb", ex, hdr_y, ew, hdr_h, function() ctx.modal = { type = "ember_details" }; audio.play("click") end)
      end
      -- Clean transparent hitbox aligned directly to the spotless homepage artwork's PLAY > control
      ui_w.hitbox(ctx.ui, "btn_play", fx + fw * 0.786, fy + fh * 0.882, fw * 0.200, fh * 0.090, function() audio.set_track("prep"); audio.stop_music(); ctx.modal = { type = "run_select" }; audio.play("click") end)
    end
    draw_modal(fx, fy, fw, fh)
    draw_floating_kb(fx, fy, fw, fh)
    return
  end

  -- ACTIVE TABLETOP GAMEPLAY (Fullscreen edge-to-edge backdrop!)
  love.graphics.setColor(P.bgOuter[1], P.bgOuter[2], P.bgOuter[3], 1)
  love.graphics.rectangle("fill", fx, fy, fw, fh)
  local st = ctx.state
  local cmd = content.COMMANDERS[st.commanderId] or content.COMMANDERS.warlord
  local wdef = run_mgr.current_wave_def(st)
  local locks = 0
  for i = 1, 9 do if st.slot.locks[i] then locks = locks + 1 end end
  local spin_cost = st.economy.spinCost + locks * cmd.lockCost

  -- Top HUD Strip (clean edge-to-edge spacing, includes PWR X vs Y right beside stats!)
  local wave_cap = (st.mode == "boss_rush") and "/5" or (st.endless and "+" or "/12")
  local acc_lv = (ctx.account and ctx.account.level) or 1
  local apwr, epwr = 0, 0
  if ctx.screen == "combat" and ctx.combatSim then
    apwr = combat_mod.compute_army_power(ctx.combatSim.allies)
    epwr = combat_mod.compute_army_power(ctx.combatSim.enemies)
  else
    local effs = {}
    local active_p = get_active_units()
    for i, u in ipairs(active_p) do effs[i] = units_mod.compute_effective_stats(u, st.relics, { gold = st.economy.gold }) end
    apwr = combat_mod.compute_army_power(effs)
    local debt_scale = has(st.relics, "debt_seal") and 0.55 or 1.0
    epwr = combat_mod.compute_wave_power(wdef, {
      overclockDebt = st.economy.overclockDebt or 0,
      fateDebt = st.fateDebt or 0,
      debtScale = debt_scale,
    })
  end
  local hud_stats = "W" .. st.wave .. wave_cap .. "  Lv" .. acc_lv .. "  HP" .. st.lives .. "  " .. st.economy.gold .. "g  G" .. (st.economy.gems or 0) .. "  C" .. (st.economy.coins or 0) .. "  B" .. (st.economy.bandages or 0) .. "  R" .. st.economy.rerolls .. "  " .. #st.units .. "/" .. st.armyCap .. (st.fateDebt > 0 and ("  D" .. math.floor(st.fateDebt * 100) .. "%") or "")
  local pwr_txt = "  PWR " .. tostring(apwr) .. " vs " .. tostring(epwr)
  local hud_font = love.graphics.getFont and love.graphics.getFont() or nil
  local stats_w = (hud_font and hud_font.getWidth) and hud_font:getWidth(hud_stats) or (#hud_stats * 6.5)
  ui_w.rect_bevel(fx + 8, 6, fw - 16, 30, P.plumMid, P.plumHi, P.plumDark, P.plumDark)
  love.graphics.setColor(P.goldLight)
  love.graphics.print(hud_stats, fx + 16, 14)
  love.graphics.setColor(epwr > apwr and P.crimson or P.gold)
  love.graphics.print(pwr_txt, fx + 16 + stats_w, 14)
  ui_w.button(ctx.ui, "hud_tr",  fx + fw - 332, 10, 56, 22, "Vault", { style = "gold", onClick = function() ctx.modal = { type = "treasury" }; pull_cloud_now(false); audio.play("click") end })
  ui_w.button(ctx.ui, "hud_sto", fx + fw - 270, 10, 56, 22, "Store", { style = "crimson", onClick = function() ctx.modal = { type = "store" }; pull_cloud_now(false); audio.play("click") end })
  ui_w.button(ctx.ui, "hud_map", fx + fw - 208, 10, 48, 22, "Map", { style = "sky", onClick = function()
    if not st.arenaMap then st.arenaMap = arena_maps.create_progress(st.preferredBiome or "ancient_forest") end
    if st.arenaMap.biomeId and st.preferredBiome ~= st.arenaMap.biomeId then
      st.preferredBiome = st.arenaMap.biomeId
    end
    ctx.selMapNodeId = st.arenaMap.available[1] or st.arenaMap.currentNodeId
    ctx.modal = { type = "world_map" }; audio.play("click")
  end })
  ui_w.button(ctx.ui, "hud_spd", fx + fw - 154, 10, 46, 22, ctx.speed .. "x", { onClick = function() ctx.speed = (ctx.speed % 3) + 1 end })
  ui_w.button(ctx.ui, "hud_pau", fx + fw - 102, 10, 54, 22, "Pause", { onClick = function() ctx.paused = true; ctx.modal = { type = "pause" } end })
  ui_w.rect_bevel(fx + fw - 42, 10, 28, 22, { 0.09, 0.14, 0.24, 0.95 }, { 0.92, 0.74, 0.30, 1 }, P.plumDark, { 0.92, 0.74, 0.30, 1 })
  hd.draw_gear_icon(fx + fw - 28, 21, 7, { 1.0, 0.92, 0.68, 1 })
  ui_w.hitbox(ctx.ui, "hud_aud", fx + fw - 42, 10, 28, 22, function() ctx.modal = { type = "settings" } end)

  -- Dynamic FULL-WIDTH Edge-to-Edge Gameplay Layout (ZERO blank side space on 20:9 / ultrawide!)
  local gpad = 8
  local left_x = fx + gpad
  local extra_w = math.max(0, fw - VW)
  local left_w = 250 + math.floor(extra_w * 0.24)
  local btn_gap = 6
  local u_w = math.floor((left_w - btn_gap * 2) / 3)
  local slot_w = left_w - 8

  -- LEFT: Expanded Slot Cabinet
  ctx.slotRect = { x = left_x, y = 48, w = slot_w + 8, h = 224 }
  slot_view.draw(ctx.sv, ctx.ui, st.slot, left_x, 48, slot_w + 8, 224, tostring(spin_cost), ctx.wildMode, {
    onSpin = do_spin,
    onCell = handle_cell_click,
    onNudge = function(col) ctx.nudgeMode = true; ctx.rotateMode = false; ctx.wildMode = false; handle_cell_click(col) end,
  }, { nudge = ctx.nudgeMode, rotate = ctx.rotateMode })
  -- Clean full-width FIGHT button (no "lever" / cost text!)
  ui_w.button(ctx.ui, "btn_fgt", left_x, 278, left_w, 34, ctx.mpState and ctx.mpState.turn == 1 and "P1 -> P2 DRAFT" or "FIGHT", { style = "crimson", disabled = ctx.screen ~= "prep" or ctx.sv.spinning, onClick = start_combat })

  -- Fortune bar
  local fpct = math.min(1, st.slot.fortuneCharge / slot_engine.FORTUNE_THRESHOLD)
  ui_w.rect_bevel(left_x, 318, left_w, 16, P.plumDark, P.plumHi, P.plumDark, P.plumDark)
  love.graphics.setColor(fpct >= 1 and P.gold or P.sky); love.graphics.rectangle("fill", left_x + 2, 320, (left_w - 4) * fpct, 12)
  love.graphics.setColor(P.textLight); love.graphics.printf(fpct >= 1 and "FORTUNE READY" or ("Fortune " .. math.floor(fpct * 100) .. "%"), left_x, 319, left_w, "center")

  -- 3x2 Utility Tools
  ui_w.button(ctx.ui, "u_nd", left_x, 340, u_w, 24, "Nudge " .. (st.economy.nudges or 0), { active = ctx.nudgeMode, disabled = ctx.screen ~= "prep" or (st.economy.nudges or 0) <= 0, onClick = function()
    ctx.nudgeMode = not ctx.nudgeMode; ctx.rotateMode = false; ctx.wildMode = false; ctx.absorbMode = false; audio.play("click")
    notify(ctx.nudgeMode and "Tap a reel column to Nudge!" or "Nudge cancelled.", 1.5)
  end })
  ui_w.button(ctx.ui, "u_rt", left_x + u_w + btn_gap, 340, u_w, 24, "Rot " .. (st.economy.rotates or 0), { active = ctx.rotateMode, disabled = ctx.screen ~= "prep" or (st.economy.rotates or 0) <= 0, onClick = function()
    ctx.rotateMode = not ctx.rotateMode; ctx.nudgeMode = false; ctx.wildMode = false; ctx.absorbMode = false; audio.play("click")
    notify(ctx.rotateMode and "Tap a reel cell to Rotate 2x2!" or "Rotate cancelled.", 1.5)
  end })
  ui_w.button(ctx.ui, "u_oc", left_x + (u_w + btn_gap) * 2, 340, left_w - (u_w + btn_gap) * 2, 24, st.slot.overclockActive and "Boost ON" or "Boost", { active = st.slot.overclockActive, disabled = ctx.screen ~= "prep", onClick = function()
    st.slot.overclockActive = not st.slot.overclockActive
    st.economy.overclockDebt = st.slot.overclockActive and math.min(0.45, st.economy.overclockDebt + 0.18) or math.max(0, st.economy.overclockDebt - 0.18)
    audio.play("click"); save.save_run(st.saveSlot, st)
    notify(st.slot.overclockActive and "Boost ON! 2x Wild & +45% Coins (+18% debt)" or "Boost OFF — normal odds.", 1.8)
  end })
  ui_w.button(ctx.ui, "u_wl", left_x, 368, u_w, 24, "Wild " .. st.economy.wildTokens, { active = ctx.wildMode, disabled = ctx.screen ~= "prep" or st.economy.wildTokens <= 0, onClick = function()
    ctx.wildMode = not ctx.wildMode; ctx.nudgeMode = false; ctx.rotateMode = false; ctx.absorbMode = false; audio.play("click")
    notify(ctx.wildMode and "Tap a reel cell to turn Wild!" or "Wild cancelled.", 1.5)
  end })
  ui_w.button(ctx.ui, "u_db", left_x + u_w + btn_gap, 368, u_w, 24, "Debt", { onClick = function() audio.play("click"); ctx.modal = { type = "debt" } end })
  ui_w.button(ctx.ui, "u_ds", left_x + (u_w + btn_gap) * 2, 368, left_w - (u_w + btn_gap) * 2, 24, "Destiny", { active = st.destinyMod ~= nil, onClick = function() audio.play("click"); ctx.modal = { type = "destiny" } end })

  -- Col Reroll row
  for c = 1, 3 do
    local rw = (c == 3) and (left_w - (u_w + btn_gap) * 2) or u_w
    ui_w.button(ctx.ui, "rr_" .. c, left_x + (c - 1) * (u_w + btn_gap), 396, rw, 22, "C" .. c .. (st.economy.rerolls > 0 and " 1R" or (" " .. st.economy.colRerollCost .. "g")), { disabled = ctx.screen ~= "prep" or ctx.sv.spinning, onClick = function()
      ctx.nudgeMode = false; ctx.rotateMode = false; ctx.wildMode = false; ctx.absorbMode = false
      local res = run_mgr.reroll_column(st, ctx.meta, c)
      if res.ok then
        audio.play("spin")
        local sr = ctx.slotRect or { x = left_x, y = 48, w = slot_w + 8, h = 224 }
        slot_view.trigger_sparks(ctx.sv, { c, c + 3, c + 6 }, sr.x, sr.y, sr.w, sr.h)
        apply_eval_fx(res, "Col " .. c .. " Reroll")
      else notify(res.reason) end
    end })
  end

  -- Recessed Core / Relic / Equipment Square Tray (expanded to left_w!)
  ui_w.rect_bevel(left_x, 424, left_w, 104, { 0.14, 0.11, 0.14, 1 }, P.plumDark, P.plumDark, P.plumDark)
  local tray = {}
  for _, cid in ipairs(st.cores) do tray[#tray + 1] = { id = cid, label = items.CORES[cid].name, tip = items.CORES[cid].desc, col = P.sky } end
  for _, rid in ipairs(st.relics) do tray[#tray + 1] = { id = rid, label = items.RELICS[rid].name, tip = items.RELICS[rid].desc, col = P.gold } end
  for _, eid in ipairs(st.inventoryEquipment) do tray[#tray + 1] = { id = eid, label = items.EQUIPMENT[eid].name, tip = items.EQUIPMENT[eid].desc, col = P.violet, eqId = eid } end
  local slot_step = math.floor((left_w - 12) / 5)
  for i = 1, math.min(10, #tray) do
    local tx = left_x + 6 + ((i - 1) % 5) * slot_step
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

  -- RIGHT: Expanded Edge-to-Edge Parchment Battlefield + Side Bookmark Tabs!
  local right_edge = fx + fw - gpad
  local tab_w = 54
  local bx = left_x + left_w + 12
  local by, bh = 46, 294
  local bw = right_edge - tab_w - 4 - bx
  ctx.arenaRect = { x = bx + 8, y = by + 8, w = bw - 16, h = bh - 16 }
  ui_w.parch_panel(bx, by, bw, bh, true)
  local sel_u = nil
  for _, u in ipairs(st.units) do if u.uid == ctx.selectedUid then sel_u = u end end
  battle_view.draw(ctx.bv, ctx.ui, bx + 8, by + 8, bw - 16, bh - 16, {
    mode = ctx.screen == "combat" and "combat" or "prep",
    biomeId = wdef.biome,
    units = (ctx.screen == "combat") and st.units or get_active_units(),
    waveDef = wdef,
    combatSim = ctx.combatSim,
    selectedUnit = sel_u,
    absorbMode = ctx.absorbMode,
    computeStats = function(u) return units_mod.compute_effective_stats(u, st.relics) end,
    onCell = handle_board_click,
    onFocus = function(uid) if ctx.combatSim then ctx.combatSim.focusEnemyUid = uid; st.order = "focus"; ctx.combatSim.order = "focus"; notify("Focusing target!") end end,
  })
  -- Live Owned Gear / Store Sword quick-cycle & Store Hero Deploy strip aligned cleanly right!
  do
    local acc_g = ctx.account or accounts.get_active()
    local eq_sw = ctx.meta.equippedSword or store_cat.get_sword("sword_iron")
    local gx = right_edge - 178
    ui_w.button(ctx.ui, "btn_sw_cyc", gx, 348, 178, 22, "Blade: " .. (eq_sw and eq_sw.name:sub(1, 14) or "Iron"), { style = "plum", onClick = function()
      local owned_sw = {}
      for _, it in ipairs(store_cat.by_type("sword")) do
        if it.id == "sword_iron" or accounts.owns(acc_g, it.id) then owned_sw[#owned_sw + 1] = it end
      end
      if #owned_sw <= 1 then notify("Buy more Swords in Store!"); return end
      local idx = 1
      for k, s in ipairs(owned_sw) do if s.id == (acc_g.equippedSword or "sword_iron") then idx = k; break end end
      local nxt = owned_sw[(idx % #owned_sw) + 1]
      acc_g.equippedSword = nxt.id; accounts.save(acc_g)
      ctx.meta.equippedSword = store_cat.get_sword(nxt.id); save.save_meta(ctx.meta)
      if ctx.combatSim then ctx.combatSim.swordColor = nxt.color end
      audio.play("click"); notify("Equipped " .. nxt.name .. "!", 1.6)
    end })
    if ctx.screen == "prep" then
      local dep_hero = nil
      for _, it in ipairs(store_cat.by_type("character")) do
        if accounts.owns(acc_g, it.id) and not has(st.deployedStoreHeroes, it.id) then dep_hero = it; break end
      end
      if dep_hero then
        ui_w.button(ctx.ui, "btn_qdep", gx, 374, 178, 22, "+ Deploy " .. dep_hero.name:sub(1, 10), { style = "gold", onClick = function()
          if #st.units >= math.min(9, st.armyCap) then notify("Army cap reached!"); return end
          local fr, fc = find_free_deploy_cell((dep_hero.unitId == "arcanist" or dep_hero.unitId == "skirmisher") and 0 or 2)
          local u = units_mod.create_unit(dep_hero.unitId or "vanguard", fr, fc, { advanced = true })
          u.name = dep_hero.name; u.storeHeroId = dep_hero.id; u.benched = false
          st.units[#st.units + 1] = u
          st.deployedStoreHeroes = st.deployedStoreHeroes or {}
          st.deployedStoreHeroes[#st.deployedStoreHeroes + 1] = dep_hero.id
          ensure_new_unit_active(u)
          ctx.selectedUid = u.uid; audio.play("evolve"); notify(dep_hero.name .. " deployed!")
        end })
      end
    end
  end
  -- Arena surface stays completely clean (PWR moved to top-left HUD strip!)

  -- Cancel Banner inside Arena (clamped cleanly inside bw!)
  if ctx.absorbMode or ctx.wildMode or ctx.nudgeMode or ctx.rotateMode then
    local txt = ctx.absorbMode and "Tap another unit to absorb" or ctx.wildMode and "Tap a reel cell -> Wild" or ctx.nudgeMode and "Tap column to Nudge" or "Tap cell to rotate 2x2"
    local cb_w = math.min(320, bw - 24)
    local cb_x = bx + math.floor((bw - cb_w) / 2)
    ui_w.parch_panel(cb_x, by + bh - 44, cb_w, 30, false)
    love.graphics.setColor(P.ink); love.graphics.printf(txt, cb_x + 10, by + bh - 36, cb_w - 78, "left")
    ui_w.button(ctx.ui, "cn_mode", cb_x + cb_w - 66, by + bh - 41, 60, 24, "Cancel", { style = "crimson", onClick = function() ctx.absorbMode = false; ctx.wildMode = false; ctx.nudgeMode = false; ctx.rotateMode = false end })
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

  -- Chunky Army Tile Bar hugging parchment frame (HD chroma-keyed sprites + Bench badge!)
  local active_set = {}
  for _, au in ipairs(get_active_units()) do active_set[au.uid] = true end
  local max_slots = math.min(9, math.max(#st.units, st.armyCap))
  for i = 1, max_slots do
    local tx, ty = bx + (i - 1) * 56, 348
    local u = st.units[i]
    if u then
      local is_act = (active_set[u.uid] == true)
      local bg = (not is_act) and { 0.16, 0.18, 0.24, 1 } or (u.uid == ctx.selectedUid) and { 0.44, 0.33, 0.14, 1 } or u.evolutionId and { 0.31, 0.23, 0.12, 1 } or u.advanced and { 0.14, 0.28, 0.38, 1 } or P.plumMid
      local bd = (u.uid == ctx.selectedUid) and P.gold or (not is_act) and { 0.45, 0.48, 0.56, 1 } or u.advanced and P.sky or P.plumDark
      ui_w.rect_bevel(tx, ty, 50, 48, bg, bd, P.plumDark, P.plumDark)
      local hsp = hd.get_sprite(u.evolutionId or u.baseId)
      if hsp then
        local sf = 40 / math.max(hsp.w, hsp.h)
        love.graphics.setColor(1, 1, 1, (not is_act) and 0.62 or 1)
        love.graphics.draw(hsp.img, hsp.quad, tx + 25 - hsp.w * sf / 2, ty + 25 - hsp.h * sf / 2, 0, sf, sf)
      else
        love.graphics.setColor(1, 1, 1, (not is_act) and 0.62 or 1); love.graphics.draw(sprites.get(u.evolutionId or u.baseId), tx + 9, ty + 7, 0, 2.7, 2.7)
      end
      if u.stars > 1 then love.graphics.setColor(P.gold); love.graphics.print(string.rep("*", u.stars), tx + 3, ty + 1) end
      if not is_act then love.graphics.setColor(P.sky); love.graphics.print("B", tx + 4, ty + 32) end
      if u.locked then love.graphics.setColor(P.goldLight); love.graphics.print("L", tx + 38, ty + 32) end
      ui_w.hitbox(ctx.ui, "at_" .. u.uid, tx, ty, 50, 48, function() ctx.selectedUid = u.uid; audio.play("click") end)
    else
      ui_w.rect_bevel(tx, ty, 50, 48, { 0.14, 0.11, 0.14, 1 }, P.plumDark, P.plumDark, P.plumDark)
    end
  end
  -- Inline Hero Forge quick-launch tile next to Army Bar
  if ctx.screen == "prep" and max_slots < 11 then
    ui_w.button(ctx.ui, "btn_hf_in", bx + max_slots * 56, 356, 74, 32, "Forge +", { style = "sky", onClick = function() ctx.modal = { type = "hero_forge" }; pull_cloud_now(false); audio.play("click") end })
  end

  -- Tactical Orders Bar + Emote + Squad Switcher (anchored to dynamic bx / right_edge!)
  local orders = { { "balanced", "Bal" }, { "aggressive", "Agg" }, { "hold", "Hold" }, { "protect", "Def" }, { "focus", "Foc" }, { "retreat", "Ret" } }
  for i, ord in ipairs(orders) do
    ui_w.button(ctx.ui, "ord_" .. ord[1], bx + (i - 1) * 56, 404, 52, 24, ord[2], { active = st.order == ord[1], onClick = function() st.order = ord[1]; if ctx.combatSim then ctx.combatSim.order = ord[1] end end })
  end
  ui_w.button(ctx.ui, "btn_emote", bx + 342, 404, 64, 24, "Emote", { active = ctx.emoteOpen, style = "parch", onClick = function() ctx.emoteOpen = not ctx.emoteOpen; audio.play("click") end })
  if #st.units >= 2 and ctx.screen == "prep" then
    love.graphics.setColor(P.goldLight); love.graphics.print("Fight:", bx + 410, 409)
    local dl_x0 = bx + 448
    local all_w = 54
    local step = 24
    local avail = math.max(step, right_edge - dl_x0 - all_w - 6)
    local max_fit = math.max(5, math.floor(avail / step))
    local btn_count = math.min(#st.units - 1, max_fit)
    for n = 1, btn_count do
      ui_w.button(ctx.ui, "dl_" .. n, dl_x0 + (n - 1) * step, 404, 22, 24, tostring(n), { active = st.deployLimit == n, onClick = function() set_deploy_limit(n) end })
    end
    ui_w.button(ctx.ui, "dl_all", dl_x0 + btn_count * step + 4, 404, all_w, 24, "ALL(" .. #st.units .. ")", { active = st.deployLimit == nil, onClick = function() set_deploy_limit(nil) end })
  elseif #st.units >= 2 and ctx.screen == "combat" and ctx.combatSim then
    local bx_t = bx + 414
    for _, u in ipairs(st.units) do
      local alive_in = false
      for _, a in ipairs(ctx.combatSim.allies) do if a.alive and a.uid == u.uid then alive_in = true end end
      if not alive_in and bx_t < right_edge - 150 then
        local target_u = u
        ui_w.button(ctx.ui, "tg_" .. u.uid, bx_t, 404, 56, 24, "IN:" .. u.name:sub(1, 3), { style = "sky", onClick = function() tag_in_reserve(target_u, "swap") end })
        bx_t = bx_t + 60
      end
    end
  end
  if ctx.screen == "combat" and ctx.combatSim then
    local has_fallen = false
    for _, a in ipairs(ctx.combatSim.allies or {}) do if not a.alive then has_fallen = true; break end end
    local bc = (st.economy.bandages or 0)
    ui_w.button(ctx.ui, "btn_bnd", right_edge - 142, 404, 86, 24, (has_fallen and "REV " or "HEAL ") .. bc, { style = has_fallen and "gold" or "sky", disabled = bc <= 0, onClick = function()
      local ok, res = combat_mod.use_bandage(ctx.combatSim, ctx.selectedUid)
      if not ok then notify(res); return end
      economy.spend_bandages(st.economy, 1)
      if res.mode == "revive" then
        ctx.meta.bandagesRevived = (ctx.meta.bandagesRevived or 0) + 1
        save.save_meta(ctx.meta)
        notify("REVIVED " .. res.hero.name .. " +" .. res.amount .. " HP!", 2.0)
      else
        notify("Healed " .. res.hero.name .. " +" .. res.amount .. " HP!", 1.5)
      end
      drain_events()
      save.save_run(st.saveSlot, st)
    end })
    love.graphics.setColor(P.goldLight); love.graphics.print(string.format("%.1fs", ctx.combatSim.time), right_edge - 48, 409)
  end
  if ctx.emoteOpen then
    local acc = ctx.account or accounts.get_active()
    local tw0, th0 = math.min(480, fw - 20), 108
    local tx0 = math.max(fx + 8, math.min(fx + fw - tw0 - 8, bx + math.floor((bw - tw0) / 2)))
    local ty0 = math.max(fy + 8, math.min(fy + fh - th0 - 8, 288))
    ui_w.hitbox(ctx.ui, "em_bg", fx, fy, fw, fh, function() ctx.emoteOpen = false; audio.play("click") end)
    ui_w.hitbox(ctx.ui, "em_panel", tx0, ty0, tw0, th0, function() end)
    ui_w.rect_bevel(tx0, ty0, tw0, th0, { 0.06, 0.09, 0.16, 0.98 }, P.gold, P.plumDark, P.gold)
    love.graphics.setColor(P.goldLight)
    love.graphics.print("PICK EMOTE", tx0 + 14, ty0 + 8)
    ui_w.button(ctx.ui, "em_close", tx0 + tw0 - 30, ty0 + 5, 22, 20, "X", { style = "crimson", onClick = function() ctx.emoteOpen = false; audio.play("click") end })
    for i, em in ipairs(emotes_data.EMOTES) do
      local col_i = (i - 1) % 5
      local row_i = math.floor((i - 1) / 5)
      local ex = tx0 + 10 + col_i * 93
      local ey = ty0 + 30 + row_i * 36
      local owned_em = (em.cost == 0) or accounts.owns(acc, em.id)
      ui_w.button(ctx.ui, "em_" .. em.id, ex, ey, 87, 30, owned_em and em.label or (em.label .. "*"), { style = owned_em and "parch" or "plum", onClick = function()
        if not owned_em then
          notify("Unlock " .. em.label .. " in Store!")
          return
        end
        local ax, ay, auid = 1.5, 1.0, nil
        if ctx.screen == "combat" and ctx.combatSim then
          local live = nil
          for _, a in ipairs(ctx.combatSim.allies or {}) do
            if a.alive and a.uid == ctx.selectedUid then live = a; break end
          end
          if not live then
            for _, a in ipairs(ctx.combatSim.allies or {}) do if a.alive then live = a; break end end
          end
          if not live then
            for _, e in ipairs(ctx.combatSim.enemies or {}) do if e.alive then live = e; break end end
          end
          if live then ax, ay, auid = live.x or 1.5, live.y or 1.0, live.uid end
        else
          local anchor = sel_u or st.units[1]
          if anchor then ax, ay, auid = anchor.col or 1.5, anchor.row or 1.0, anchor.uid end
        end
        local epx, epy = battle_view.cell_center(bx + 8, by + 8, bw - 16, bh - 16, ax, ay, (ctx.combatSim and ctx.combatSim.biomeId) or (ctx.state and ctx.state.preferredBiome) or "ancient_forest")
        battle_view.add_emote(ctx.bv, ax, ay, em, auid, epx, epy)
        audio.play_emote(em.id)
        notify("Emote: " .. em.label, 1.6)
        ctx.emoteOpen = false
      end })
    end
  end

  -- Bottom Unit Inspector Card (expands edge-to-edge!)
  local insp_w = right_edge - bx
  ui_w.rect_bevel(bx, 434, insp_w, 94, P.plumMid, P.plumHi, P.plumDark, P.plumDark)
  if sel_u then
    local eff = units_mod.compute_effective_stats(sel_u, st.relics, { gold = st.economy.gold })
    local ab = units_mod.get_unit_ability(sel_u)
    ui_w.rect_bevel(bx + 10, 444, 52, 52, P.parch, P.parchLight, P.parchShade, P.plumDark)
    local hd_sel = hd.get_sprite(sel_u.evolutionId or sel_u.baseId)
    if hd_sel then
      local s_fit = 46 / math.max(hd_sel.w, hd_sel.h)
      love.graphics.setColor(1, 1, 1)
      love.graphics.draw(hd_sel.img, hd_sel.quad, bx + 36 - hd_sel.w * s_fit / 2, 470 - hd_sel.h * s_fit / 2, 0, s_fit, s_fit)
    else
      love.graphics.setColor(1, 1, 1); love.graphics.draw(sprites.get(sel_u.evolutionId or sel_u.baseId), bx + 16, 450, 0, 3.2, 3.2)
    end
    love.graphics.setColor(units_mod.get_unit_color(sel_u))
    local star_txt = string.rep("*", sel_u.stars or 1)
    love.graphics.print(sel_u.name .. (sel_u.advanced and " [ADV]" or "") .. "  [" .. star_txt .. "]", bx + 72, 446)
    love.graphics.setColor(P.textDim)
    love.graphics.print(ab.name .. ": " .. ab.desc, bx + 72, 464)
    love.graphics.setColor(P.goldLight)
    love.graphics.print("HP " .. eff.maxHp .. "  ATK " .. eff.attack .. "  MAG " .. eff.magicPower .. "  ARM " .. eff.armor .. "  SPD " .. string.format("%.2f", eff.attackSpeed) .. "  CRIT " .. math.floor(eff.critChance * 100) .. "%", bx + 72, 484)
    if sel_u.trait or sel_u.element then
      love.graphics.setColor(P.sky)
      love.graphics.print("Trait: " .. (sel_u.trait or "none") .. "   Elem: " .. (sel_u.element or "none") .. "   Log: " .. (st.logs[1] or ""), bx + 12, 506)
    else
      love.graphics.setColor(P.textDim); love.graphics.print(st.logs[1] or "", bx + 12, 506)
    end
    ui_w.button(ctx.ui, "in_lk", right_edge - 216, 446, 66, 26, sel_u.locked and "Unlock" or "Lock", { active = sel_u.locked, onClick = function() sel_u.locked = not sel_u.locked; audio.play("click") end })
    ui_w.button(ctx.ui, "in_ab", right_edge - 144, 446, 68, 26, ctx.absorbMode and "Cancel" or "Absorb", { active = ctx.absorbMode, disabled = ctx.screen ~= "prep" or #st.units < 2, onClick = function() ctx.absorbMode = not ctx.absorbMode; ctx.wildMode = false end })
    if sel_u.readyToEvolve and not sel_u.evolutionId then
      ui_w.button(ctx.ui, "in_ev", right_edge - 70, 446, 60, 26, "Evolve", { style = "gold", onClick = function() ctx.modal = { type = "evolve", unit = sel_u } end })
    end
    if ctx.screen == "prep" then
      ui_w.button(ctx.ui, "in_rep", right_edge - 144, 478, 68, 24, "Replace", { style = "sky", disabled = sel_u.locked, onClick = function()
        ctx.modal = { type = "replace_unit", targetUid = sel_u.uid }
        pull_cloud_now(false)
        audio.play("click")
      end })
      ui_w.button(ctx.ui, "in_rm", right_edge - 70, 478, 60, 24, "Remove", { style = "crimson", disabled = sel_u.locked or #st.units < 2, onClick = function()
        local ok, res = remove_deployed_unit(sel_u.uid)
        if ok then notify("Removed " .. res.name .. " from squad") else notify(res) end
        audio.play("click")
      end })
    end
  end

  draw_modal(fx, fy, fw, fh)
  draw_floating_kb(fx, fy, fw, fh)

  -- Toast notification docked cleanly at bottom-center of arena (clamped within bw!)
  if ctx.toast then
    local tw_t = math.min(360, bw - 20)
    local tx_t = bx + math.floor((bw - tw_t) / 2)
    ui_w.parch_panel(tx_t, by + bh - 38, tw_t, 26, false)
    love.graphics.setColor(P.ink); love.graphics.printf(ctx.toast, tx_t + 6, by + bh - 32, tw_t - 12, "center")
  end
end

function M.mousepressed(mx, my, button)
  if button ~= 1 then return end
  if ctx.floatKb and ctx.textFocus and ctx.kbDragRect then
    local dr = ctx.kbDragRect
    if mx >= dr.x and mx <= dr.x + dr.w and my >= dr.y and my <= dr.y + dr.h then
      ctx.kbDragging = true
      ctx.kbDragDX = mx - (ctx.kbX or dr.x)
      ctx.kbDragDY = my - (ctx.kbY or dr.y)
      return
    end
  end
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
  if ctx.kbDragging then
    ctx.kbX = mx - (ctx.kbDragDX or 0)
    ctx.kbY = my - (ctx.kbDragDY or 0)
    return
  end
  if ctx.leverDragging and ctx.sv then
    local delta = math.max(0, my - ctx.leverStartY)
    slot_view.set_lever_pull(ctx.sv, math.min(1, 0.35 + delta / 75), true)
  end
end

function M.mousereleased()
  if ctx.kbDragging then
    ctx.kbDragging = false
    return
  end
  if ctx.leverDragging and ctx.sv then
    ctx.leverDragging = false
    slot_view.set_lever_pull(ctx.sv, 0, false)
    do_spin()
  end
end

function M.textinput(t)
  append_input_char(t)
end

function M.keypressed(key)
  if ctx.textFocus then
    if key == "backspace" then
      local ctrl = (type(love) == "table" and love.keyboard and love.keyboard.isDown)
        and (love.keyboard.isDown("lctrl") or love.keyboard.isDown("rctrl") or love.keyboard.isDown("lgui") or love.keyboard.isDown("rgui"))
      if ctrl then ctx.inputs[ctx.textFocus] = "" else backspace_input() end
      return
    elseif key == "delete" then
      ctx.inputs[ctx.textFocus] = ""
      return
    elseif key == "tab" then
      local shift = (type(love) == "table" and love.keyboard and love.keyboard.isDown)
        and (love.keyboard.isDown("lshift") or love.keyboard.isDown("rshift"))
      if ctx.screen == "auth" then step_auth_focus(shift and -1 or 1) else set_text_focus(nil) end
      return
    elseif key == "return" then
      if ctx.screen == "auth" then step_auth_focus(1) else set_text_focus(nil) end
      return
    elseif key == "escape" then
      set_text_focus(nil); return
    end
    return
  end
  if ctx.screen == "splash" then
    if hd.is_ready() then ctx.screen = supabase.is_auth_gate_done() and "menu" or "auth"; audio.set_track("menu"); audio.apply_volume() end
    return
  end
  if key == "escape" then
    if ctx.emoteOpen then ctx.emoteOpen = false; audio.play("click")
    elseif ctx.modal then ctx.modal = nil; ctx.paused = false; ctx.confirmReset = false; ctx.confirmExit = false
    else ctx.absorbMode, ctx.wildMode, ctx.nudgeMode, ctx.rotateMode = false, false, false, false end
  elseif ctx.modal then
    -- Block gameplay hotkeys while a modal is open!
    if (key == "p" or key == "c" or key == "s") and ctx.modal.type == (key == "p" and "pause" or (key == "c" and "codex" or "shop")) then
      ctx.modal = nil; ctx.paused = false
    end
  elseif ctx.screen == "prep" then
    if key == "space" then do_spin()
    elseif key == "return" then start_combat()
    elseif (key == "1" or key == "2" or key == "3") and not ctx.sv.spinning then
      local col = tonumber(key)
      ctx.nudgeMode = false; ctx.rotateMode = false; ctx.wildMode = false; ctx.absorbMode = false
      local res = run_mgr.reroll_column(ctx.state, ctx.meta, col)
      if res.ok then
        audio.play("spin")
        local sr = ctx.slotRect or { x = 10, y = 48, w = 250, h = 224 }
        slot_view.trigger_sparks(ctx.sv, { col, col + 3, col + 6 }, sr.x, sr.y, sr.w, sr.h)
        apply_eval_fx(res, "Col " .. col .. " Reroll")
      else notify(res.reason) end
    elseif key == "p" then ctx.paused = true; ctx.modal = { type = "pause" }
    elseif key == "c" then ctx.modal = { type = "codex" }
    elseif key == "s" then
      if not ctx.state.shopState then
        local rsvc = rng_mod.RngService.restore(ctx.state.rngSnap)
        ctx.state.shopState = rewards.generate_shop_offers(ctx.state, rsvc:stream("rewards"), { extraSlot = has(ctx.meta.unlocks, "shop_slot"), discountMult = has(ctx.meta.unlocks, "shop_discount") and 0.85 or 1.0 })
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
    local max_page = math.max(1, math.ceil(#meta_data.SYNERGIES / 6))
    if y < 0 and (ctx.synPage or 1) < max_page then ctx.synPage = (ctx.synPage or 1) + 1
    elseif y > 0 and (ctx.synPage or 1) > 1 then ctx.synPage = (ctx.synPage or 1) - 1 end
  end
end

function M.on_focus(focused)
  if focused and supabase.is_signed_in() then
    if supabase.is_dirty() then
      sync_cloud_now()
    else
      pull_cloud_now(true)
    end
  end
end

function M.on_quit()
  if ctx.meta then pcall(save.save_meta, ctx.meta) end
  if ctx.state and ctx.state.saveSlot then pcall(save.save_run, ctx.state.saveSlot, ctx.state) end
  pcall(audio.stop_music)
end

return M
