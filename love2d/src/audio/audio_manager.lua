-- Procedural Multi-Track LÖVE2D SoundData Audio Engine
-- Supports 4 distinct looping music tracks (menu, prep, combat, boss) & rich distinct action SFX.
local M = {}

local sfx = {}
local sfx_pools = {}
local active_sfx = {}
local MAX_SFX_VOICES = 14
local REAL_SFX_PATHS = {
  hit       = "assets/audio/sfx_heavy_hit.ogg",
  shield    = "assets/audio/sfx_shield_block.ogg",
  arrow     = "assets/audio/sfx_arrow_shot.wav",
  fireball  = "assets/audio/sfx_fire_blast.wav",
  defeat    = "assets/audio/sfx_defeat.wav",
  crit      = "assets/audio/sfx_crit_slam.ogg",
  lightning = "assets/audio/sfx_magic_spell.ogg",
  boss      = "assets/audio/sfx_boss_roar.ogg",
  hurt      = "assets/audio/sfx_enemy_hurt.ogg",
  death     = "assets/audio/sfx_enemy_death.ogg",
  coin      = "assets/audio/sfx_coin_loot.ogg",
  gem       = "assets/audio/sfx_gem_reward.ogg",
}
local REAL_SFX_POOL_PATHS = {
  clash = {
    "assets/audio/sfx_sword_clash_1.ogg",
    "assets/audio/sfx_sword_clash_2.ogg",
    "assets/audio/sfx_sword_clash_3.ogg",
  },
  slash = {
    "assets/audio/sfx_sword_slash_1.ogg",
    "assets/audio/sfx_sword_slash_2.ogg",
    "assets/audio/sfx_sword_slash_3.ogg",
    "assets/audio/sfx_sword_slash_4.wav",
  },
  fire_whoosh = {
    "assets/audio/sfx_fire_whoosh_1.ogg",
    "assets/audio/sfx_fire_whoosh_2.ogg",
  },
}
local SFX_GAIN = {
  clash = 0.70, slash = 0.72, hit = 0.78, crit = 0.88,
  shield = 0.72, arrow = 0.90, fireball = 0.80, fire_whoosh = 0.50,
  lightning = 0.82, boss = 0.88, hurt = 0.65, death = 0.82,
  coin = 0.74, gem = 0.74, match = 0.74, chest = 0.78,
  defeat = 0.86,
}
local PITCH_JITTER = { slash = 0.08, clash = 0.07, hit = 0.08, arrow = 0.06, shield = 0.05, fireball = 0.05, fire_whoosh = 0.08, death = 0.06, hurt = 0.08 }
local tracks = {}
local main_bgm = nil
local cur_track = "menu"
local BGM_MIX = {
  menu   = { vol = 0.52, pitch = 1.00 },
  prep   = { vol = 0.36, pitch = 0.98 },
  combat = { vol = 0.78, pitch = 1.00 },
  boss   = { vol = 0.88, pitch = 1.04 },
}
local state = {
  masterVol = 0.8,
  sfxEnabled = true,
  musicEnabled = true,
}

local SAMPLE_RATE = 22050

local function has_love_audio()
  return type(love) == "table" and love.sound ~= nil and love.audio ~= nil
end

local function make_tone(notes, wave)
  if not has_love_audio() then return nil end
  local total_dur = 0
  for _, n in ipairs(notes) do total_dur = total_dur + n[2] end
  local total_samples = math.max(1, math.floor(total_dur * SAMPLE_RATE))
  local sd = love.sound.newSoundData(total_samples, SAMPLE_RATE, 16, 1)

  local idx = 0
  for _, n in ipairs(notes) do
    local freq, dur, amp = n[1], n[2], n[3] or 0.28
    local n_samp = math.floor(dur * SAMPLE_RATE)
    for i = 0, n_samp - 1 do
      if idx >= total_samples then break end
      local t = i / SAMPLE_RATE
      local env = math.min(1, i / 120) * (1 - i / math.max(1, n_samp))
      local v = 0
      if freq > 0 then
        local ph = (t * freq) % 1
        if wave == "square" then v = ph < 0.5 and 1 or -1
        elseif wave == "saw" then v = ph * 2 - 1
        elseif wave == "triangle" then v = ph < 0.5 and (ph * 4 - 1) or (3 - ph * 4)
        elseif wave == "noise" then v = ((math.sin(idx * 12.9898) * 43758.5453) % 2) - 1
        else v = math.sin(2 * math.pi * freq * t) end
      end
      local s = math.max(-1, math.min(1, v * amp * env))
      sd:setSample(idx, s)
      idx = idx + 1
    end
  end
  return love.audio.newSource(sd, "static")
end

local function build_loop(seq, wave, amp)
  local notes = {}
  for i, n in ipairs(seq) do notes[i] = { n[1], n[2], amp or 0.14 } end
  local src = make_tone(notes, wave)
  if src then src:setLooping(true) end
  return src
end

function M.init(settings)
  if settings then
    local mv = tonumber(settings.masterVol)
    state.masterVol = (mv and mv == mv) and math.max(0, math.min(1, mv)) or 0.8
    state.sfxEnabled = settings.sfxEnabled ~= false
    state.musicEnabled = settings.musicEnabled ~= false
  end
  if not has_love_audio() then return end
  -- Rich distinct action SFX
  sfx.click     = make_tone({ { 540, 0.04, 0.22 } }, "square")
  -- Cool mechanical slot lever pull + rapid ascending reel whirr + lock clack
  sfx.spin      = make_tone({
    { 130, 0.055, 0.30 }, { 92, 0.04, 0.26 },
    { 240, 0.032, 0.22 }, { 320, 0.032, 0.22 }, { 420, 0.032, 0.24 }, { 560, 0.032, 0.26 }, { 700, 0.035, 0.28 },
    { 185, 0.045, 0.28 },
  }, "triangle")
  sfx.slash     = make_tone({ { 980, 0.035, 0.26 }, { 420, 0.055, 0.24 }, { 210, 0.045, 0.18 } }, "saw")
  sfx.match     = make_tone({ { 440, 0.09, 0.28 }, { 554.37, 0.09, 0.28 }, { 659.25, 0.16, 0.30 } }, "triangle")
  sfx.jackpot   = make_tone({ { 523.25, 0.08, 0.30 }, { 659.25, 0.08, 0.30 }, { 783.99, 0.10, 0.32 }, { 1046.5, 0.24, 0.34 } }, "square")
  sfx.chest     = make_tone({ { 392, 0.08, 0.26 }, { 493.88, 0.08, 0.28 }, { 587.33, 0.10, 0.30 }, { 783.99, 0.22, 0.32 } }, "triangle")
  sfx.hit       = make_tone({ { 150, 0.05, 0.22 }, { 90, 0.05, 0.18 } }, "noise")
  sfx.crit      = make_tone({ { 620, 0.05, 0.30 }, { 880, 0.09, 0.30 } }, "saw")
  -- Upgraded layered roaring Fire sound (sub ignition boom + crackle whoosh + sizzle tail!)
  sfx.fireball  = make_tone({
    { 105, 0.07, 0.36 }, { 195, 0.06, 0.34 }, { 145, 0.08, 0.32 },
    { 310, 0.04, 0.26 }, { 95, 0.09, 0.28 }, { 62, 0.11, 0.20 },
  }, "noise")
  sfx.lightning = make_tone({ { 1200, 0.05, 0.26 }, { 540, 0.07, 0.24 }, { 980, 0.05, 0.22 } }, "square")
  sfx.heal      = make_tone({ { 520, 0.08, 0.20 }, { 740, 0.12, 0.22 } }, "sine")
  sfx.evolve    = make_tone({ { 392, 0.10, 0.28 }, { 523.25, 0.10, 0.28 }, { 659.25, 0.12, 0.30 }, { 783.99, 0.22, 0.34 } }, "triangle")
  sfx.wave_clear = make_tone({
    { 392.00, 0.09, 0.28 }, { 493.88, 0.09, 0.28 }, { 587.33, 0.10, 0.32 },
    { 783.99, 0.12, 0.34 }, { 987.77, 0.28, 0.36 },
  }, "triangle")
  sfx.level_clear = make_tone({
    { 261.63, 0.08, 0.28 }, { 329.63, 0.08, 0.30 }, { 392.00, 0.08, 0.30 },
    { 523.25, 0.10, 0.34 }, { 659.25, 0.12, 0.34 }, { 783.99, 0.14, 0.36 }, { 1046.50, 0.38, 0.38 },
  }, "triangle")
  sfx.boss      = make_tone({ { 146.83, 0.22, 0.34 }, { 110.00, 0.32, 0.36 } }, "saw")
  sfx.victory   = make_tone({ { 523.25, 0.12, 0.30 }, { 659.25, 0.12, 0.30 }, { 783.99, 0.14, 0.32 }, { 1046.5, 0.36, 0.36 } }, "triangle")
  sfx.defeat    = make_tone({ { 293.66, 0.18, 0.28 }, { 261.63, 0.18, 0.26 }, { 220.00, 0.32, 0.28 } }, "saw")
  -- 10 Distinct Character Emote Chords
  sfx.emote_gg     = make_tone({ { 523.25, 0.08, 0.28 }, { 659.25, 0.08, 0.28 }, { 783.99, 0.09, 0.30 }, { 1046.5, 0.16, 0.32 } }, "triangle")
  sfx.emote_charge = make_tone({ { 196.00, 0.09, 0.28 }, { 261.63, 0.09, 0.30 }, { 392.00, 0.22, 0.32 } }, "saw")
  sfx.emote_hold   = make_tone({ { 220.00, 0.12, 0.28 }, { 330.00, 0.18, 0.26 } }, "square")
  sfx.emote_nice   = make_tone({ { 880.00, 0.07, 0.26 }, { 1108.7, 0.07, 0.26 }, { 1318.5, 0.13, 0.28 } }, "sine")
  sfx.emote_crown  = make_tone({ { 392.00, 0.09, 0.28 }, { 587.33, 0.10, 0.30 }, { 783.99, 0.20, 0.34 } }, "triangle")
  sfx.emote_laugh  = make_tone({ { 520.00, 0.06, 0.28 }, { 620.00, 0.06, 0.28 }, { 480.00, 0.06, 0.28 }, { 580.00, 0.08, 0.30 } }, "triangle")
  sfx.emote_boom   = make_tone({ { 160.00, 0.12, 0.34 }, { 95.00, 0.14, 0.34 }, { 58.00, 0.18, 0.32 } }, "noise")
  sfx.emote_ez     = make_tone({ { 440.00, 0.07, 0.28 }, { 740.00, 0.10, 0.30 }, { 980.00, 0.12, 0.28 } }, "sine")
  sfx.emote_cold   = make_tone({ { 987.77, 0.09, 0.24 }, { 1318.5, 0.09, 0.24 }, { 1661.2, 0.15, 0.24 } }, "sine")
  sfx.emote_rip    = make_tone({ { 329.63, 0.11, 0.28 }, { 311.13, 0.11, 0.28 }, { 246.94, 0.11, 0.28 }, { 196.00, 0.20, 0.30 } }, "triangle")
  sfx.clash        = sfx.slash
  sfx.shield       = sfx.heal
  sfx.arrow        = sfx.slash

  -- Override combat SFX with approved real CC0 recorded Foley (.ogg + .wav)!
  for key, path in pairs(REAL_SFX_PATHS) do
    local ok_s, src_s = pcall(function()
      if love.filesystem and love.filesystem.getInfo and not love.filesystem.getInfo(path) then return nil end
      return love.audio.newSource(path, "static")
    end)
    if ok_s and src_s then sfx[key] = src_s end
  end
  if sfx.gem then sfx.match = sfx.gem end
  if sfx.coin then sfx.chest = sfx.coin; sfx.buy = sfx.coin end
  -- Load multi-variation pools so swords & fire never sound repetitive!
  sfx_pools = {}
  for key, list in pairs(REAL_SFX_POOL_PATHS) do
    local loaded = {}
    for _, path in ipairs(list) do
      local ok_p, src_p = pcall(function()
        if love.filesystem and love.filesystem.getInfo and not love.filesystem.getInfo(path) then return nil end
        return love.audio.newSource(path, "static")
      end)
      if ok_p and src_p then loaded[#loaded + 1] = src_p end
    end
    if #loaded > 0 then
      sfx_pools[key] = loaded
      sfx[key] = loaded[1]
    end
  end

  -- Load real studio-grade stereo battle soundtrack (streamed for near-zero RAM!)
  local ok_bgm, src_bgm = pcall(function()
    if love.filesystem and love.filesystem.getInfo and not love.filesystem.getInfo("assets/audio/battle_theme.wav") then
      return nil
    end
    local s = love.audio.newSource("assets/audio/battle_theme.wav", "stream")
    if s then s:setLooping(true) end
    return s
  end)
  if ok_bgm and src_bgm then
    main_bgm = src_bgm
    tracks.menu = nil
    tracks.prep = nil
    tracks.combat = nil
    tracks.boss = nil
  else
    -- Procedural fallback loops only if battle_theme.wav is unavailable
    tracks.menu = build_loop({
      { 293.66, 0.30 }, { 349.23, 0.30 }, { 440.00, 0.30 }, { 523.25, 0.30 },
      { 587.33, 0.30 }, { 523.25, 0.30 }, { 440.00, 0.30 }, { 392.00, 0.30 },
    }, "triangle", 0.14)
    tracks.prep = build_loop({
      { 261.63, 0.24 }, { 329.63, 0.24 }, { 392.00, 0.24 }, { 329.63, 0.24 },
      { 293.66, 0.24 }, { 349.23, 0.24 }, { 440.00, 0.24 }, { 392.00, 0.24 },
    }, "triangle", 0.13)
    tracks.combat = build_loop({
      { 220.00, 0.16 }, { 261.63, 0.16 }, { 293.66, 0.16 }, { 329.63, 0.16 },
      { 392.00, 0.16 }, { 329.63, 0.16 }, { 246.94, 0.16 }, { 293.66, 0.16 },
    }, "saw", 0.08)
    tracks.boss = build_loop({
      { 146.83, 0.15 }, { 155.56, 0.15 }, { 146.83, 0.15 }, { 220.00, 0.15 },
      { 207.65, 0.15 }, { 196.00, 0.15 }, { 174.61, 0.15 }, { 164.81, 0.15 },
    }, "saw", 0.10)
  end
  M.apply_volume()
end

function M.stop_music()
  if not has_love_audio() then return end
  if main_bgm then
    pcall(function()
      main_bgm:setVolume(0)
      if main_bgm.stop then main_bgm:stop() else main_bgm:pause() end
    end)
  end
  for _, src in pairs(tracks) do
    pcall(function()
      src:setVolume(0)
      if src.stop then src:stop() else src:pause() end
    end)
  end
end

function M.set_track(name)
  if not BGM_MIX[name] then return end
  cur_track = name
  if name ~= "menu" then
    M.stop_music()
    return
  end
  M.apply_volume()
end

function M.apply_volume()
  if not has_love_audio() then return end
  -- Play main battle music ONLY on the home/menu screen (spin & active gameplay use their own SFX!)
  local play_bgm = (cur_track == "menu") and state.musicEnabled and state.masterVol > 0
  local mix = BGM_MIX[cur_track] or BGM_MIX.menu
  if main_bgm then
    if play_bgm then
      pcall(function()
        main_bgm:setVolume(state.masterVol * mix.vol)
        main_bgm:setPitch(mix.pitch)
        if not main_bgm:isPlaying() then main_bgm:play() end
      end)
    else
      pcall(function()
        main_bgm:setVolume(0)
        if main_bgm.stop then main_bgm:stop() else main_bgm:pause() end
      end)
    end
    return
  end
  for name, src in pairs(tracks) do
    if name == cur_track and play_bgm then
      pcall(function()
        src:setVolume(state.masterVol * 0.45)
        if not src:isPlaying() then src:play() end
      end)
    else
      pcall(function()
        src:setVolume(0)
        if src.stop then src:stop() else src:pause() end
      end)
    end
  end
end

local function stop_active_sfx()
  for i = #active_sfx, 1, -1 do
    pcall(function() active_sfx[i]:stop() end)
    active_sfx[i] = nil
  end
end

function M.play(name)
  if not has_love_audio() or not state.sfxEnabled or state.masterVol <= 0 then return end
  local pool = sfx_pools[name]
  local src = (pool and #pool > 0) and pool[math.random(#pool)] or sfx[name]
  if not src then return end
  -- Reclaim stopped OpenAL sources to prevent Android/iOS source exhaustion crashes!
  for i = #active_sfx, 1, -1 do
    local ok, playing = pcall(function() return active_sfx[i]:isPlaying() end)
    if not ok or not playing then table.remove(active_sfx, i) end
  end
  if #active_sfx >= MAX_SFX_VOICES then
    local oldest = table.remove(active_sfx, 1)
    pcall(function() oldest:stop() end)
  end
  local ok, clone = pcall(function() return src:clone() end)
  if not ok or not clone then return end
  pcall(function()
    local jit = PITCH_JITTER[name]
    if jit and clone.setPitch then
      clone:setPitch(1 + (math.random() * 2 - 1) * jit)
    end
    local gain = SFX_GAIN[name] or 0.72
    clone:setVolume(state.masterVol * gain)
    clone:play()
  end)
  active_sfx[#active_sfx + 1] = clone
  -- Layer subtle real fire whoosh tail under fireball blast for cinematic blaze!
  if name == "fireball" and sfx_pools.fire_whoosh then
    M.play("fire_whoosh")
  end
end

function M.play_emote(id)
  M.play(sfx[id] and id or "emote_gg")
end

function M.is_muted()
  return (not state.sfxEnabled and not state.musicEnabled) or state.masterVol <= 0
end

function M.set_all_enabled(on)
  state.sfxEnabled = on and true or false
  state.musicEnabled = on and true or false
  if not on then
    stop_active_sfx()
    if has_love_audio() and love.audio.stop then pcall(love.audio.stop) end
  end
  M.apply_volume()
  if on then M.play("click") end
end

function M.set_master(v)
  local mv = tonumber(v)
  if not mv or mv ~= mv then return end
  state.masterVol = math.max(0, math.min(1, mv))
  if state.masterVol <= 0 then stop_active_sfx() end
  M.apply_volume()
end

function M.toggle_sfx()
  state.sfxEnabled = not state.sfxEnabled
  if not state.sfxEnabled then stop_active_sfx() else M.play("click") end
  return state.sfxEnabled
end

function M.toggle_music()
  state.musicEnabled = not state.musicEnabled
  M.apply_volume()
  return state.musicEnabled
end

function M.get_state()
  return state
end

return M
