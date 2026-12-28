-- Headless LÖVE2D API Mock Smoke Test
-- Exercises main.lua, src/screens/app.lua, src/gfx/* & src/audio/* with ZERO crashes!
local noop = function() end
local dummy_obj = {}
local dummy_mt = {
  __index = function() return function() return 16 end end,
}
setmetatable(dummy_obj, dummy_mt)

local fs_store = {}
local keys_hit = 0
local font_mock = { getHeight = function() return 12 end }

local function make_img(w, h)
  return {
    getWidth = function() return w or 12 end,
    getHeight = function() return h or 12 end,
    setFilter = noop,
  }
end

local function make_source()
  local s = {}
  s.setLooping = noop
  s.setVolume = noop
  s.isPlaying = function() return false end
  s.play = noop
  s.pause = noop
  s.clone = function() return s end
  return s
end

_G.love = {
  filesystem = {
    write = function(k, v) fs_store[k] = v; return true end,
    read = function(k) return fs_store[k] end,
    getInfo = function(k) return fs_store[k] and { type = "file" } or nil end,
    remove = function(k) fs_store[k] = nil end,
  },
  sound = {
    newSoundData = function() return { setSample = noop } end,
  },
  audio = {
    newSource = make_source,
    stop = noop,
  },
  image = {
    newImageData = function(w, h) return { w = w, h = h, setPixel = noop } end,
  },
  graphics = {
    setDefaultFilter = noop,
    newFont = function() return font_mock end,
    getFont = function() return font_mock end,
    setFont = noop,
    newCanvas = function(w, h) return make_img(w, h) end,
    newImage = function(d) return make_img(d.w, d.h) end,
    getDimensions = function() return 1280, 720 end,
    setCanvas = noop,
    clear = noop,
    setColor = noop,
    setLineWidth = noop,
    setBlendMode = noop,
    setScissor = noop,
    push = noop,
    pop = noop,
    translate = noop,
    rotate = noop,
    scale = noop,
    rectangle = noop,
    circle = noop,
    ellipse = noop,
    polygon = noop,
    line = noop,
    draw = noop,
    print = noop,
    printf = noop,
  },
  mouse = {
    getPosition = function() return 640, 360 end,
  },
  window = {
    getFullscreen = function() return false end,
    setFullscreen = noop,
  },
  event = {
    quit = noop,
  },
}

require("main")
love.load()

-- Frame 1: Splash -> skip
love.draw()
love.keypressed("space")

-- Frame 2: Main menu -> click NEW RUN button area (center ~480, 255 virtual -> 640, 340 window)
love.draw()
love.mousepressed(640, 340, 1)

-- Frame 3: Active prep screen -> draw, spin via Space, open/close Codex/Shop/Odds/Debt/Settings/Pause
for _ = 1, 5 do love.update(0.05); love.draw() end
love.keypressed("space")
for _ = 1, 20 do love.update(0.05); love.draw() end

-- Open & close Codex, Shop, Pause
love.keypressed("c"); love.draw(); love.keypressed("escape")
love.keypressed("s"); love.draw(); love.keypressed("escape")
love.keypressed("p"); love.draw(); love.keypressed("escape")

-- Start combat via Enter, step combat frames!
love.keypressed("return")
for _ = 1, 40 do love.update(0.05); love.draw() end

-- Verify pixel sprite outline generation worked cleanly!
local sprites = require("src.gfx.sprites")
local sp = sprites.get("vanguard", { outline = { 1, 0.9, 0.3 } })
assert(sp:getWidth() == 14 and sp:getHeight() == 14, "Expected 1px padded outline sprite!")

local combat_mod = require("src.core.combat")
local units_mod = require("src.core.units")
local rng_mod = require("src.core.rng")
local t_rng = rng_mod.RngService.new("TAG-TEST")
local tu1 = units_mod.create_unit("vanguard", 1, 2)
local tu2 = units_mod.create_unit("arcanist", 0, 0)
local tu3 = units_mod.create_unit("ironclad", 2, 2)
local t_wave = { wave = 1, biome = "ancient_forest", scale = 1.0, spawns = { { id = "swarmer", row = 1, col = 4 } } }
local t_sim = combat_mod.create_combat_sim({ tu1 }, t_wave, {}, t_rng:stream("combat"))
local ok_sw, inc_sw = combat_mod.swap_ally(t_sim, tu1.uid, tu2, {})
assert(ok_sw == true and inc_sw.uid == tu2.uid and #t_sim.allies == 1, "swap_ally failed!")
local ok_dep, inc_dep = combat_mod.deploy_reserve_ally(t_sim, tu3, {})
assert(ok_dep == true and inc_dep.uid == tu3.uid and #t_sim.allies == 2, "deploy_reserve_ally failed!")
combat_mod.step_combat(t_sim, t_rng:stream("combat"), combat_mod.DT)

-- Verify fire blasts, pillars, emotes, hard audio mute, touch drag & battle report persistence!
local bv = require("src.gfx.battle_view")
local emotes = require("src.data.emotes")
local audio = require("src.audio.audio_manager")
local save = require("src.core.save")
local sim_bv = bv.new()
bv.add_fire_blast(sim_bv, 400, 180, 48)
bv.add_pillar(sim_bv, 450, 200, { 1, 0.2, 0.2 })
for _, em in ipairs(emotes.EMOTES) do
  bv.add_emote(sim_bv, 1, 1, em, "u_1")
  audio.play_emote(em.id)
end
bv.update(sim_bv, 0.05, true)
bv.draw(sim_bv, { hits = {}, mx = 0, my = 0 }, 280, 54, 606, 278, { mode = "prep", units = {}, waveDef = { biome = "ancient_forest", spawns = {} } })
audio.set_all_enabled(false)
assert(audio.is_muted() == true, "Expected hard mute active!")
audio.set_all_enabled(true)
save.save_battle_report({ wave = 1, mode = "campaign", outcome = "win", duration = 12.3, totalDmg = 340, units = {} })
assert(#save.load_battle_reports() >= 1, "Expected saved battle report!")
love.touchpressed(1, 300, 200); love.touchmoved(1, 300, 260); love.touchreleased(1, 300, 260)
love.keypressed("acback")

print("✓ LÖVE2D 11.5 Mock UI Smoke Test PASSED — Touch, Lever, Emotes, Fire Blasts, Pillars, Hard Mute, Reports & Combat ZERO errors!")
