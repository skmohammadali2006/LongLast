-- LongLast — Main LÖVE2D 11.5 Entry Point (Desktop + Native Android Touch & Back Button)
-- Fullscreen Edge-to-Edge Renderer: zero black pillar bars on 20:9 / ultrawide / tablet screens!
-- Safe 960x540 layout stays crisp and centered while backgrounds & frames fill 100% of physical display.
local app = require("src.screens.app")
local sentry = require("src.core.sentry_logger")

local VW, VH = 960, 540
local scale = 1
local offset_x, offset_y = 0, 0
local full_x, full_y, full_w, full_h = 0, 0, VW, VH
local last_vx, last_vy = 480, 270

local function recalc_viewport()
  local ww, wh = love.graphics.getDimensions()
  ww = math.max(1, ww or VW)
  wh = math.max(1, wh or VH)
  scale = math.max(0.001, math.min(ww / VW, wh / VH))
  offset_x = math.floor((ww - VW * scale) / 2)
  offset_y = math.floor((wh - VH * scale) / 2)
  full_x = -offset_x / scale
  full_y = -offset_y / scale
  full_w = ww / scale
  full_h = wh / scale
end

local function to_virtual(x, y)
  local vx = (x - offset_x) / math.max(0.001, scale)
  local vy = (y - offset_y) / math.max(0.001, scale)
  return vx, vy
end

function love.load()
  love.graphics.setDefaultFilter("linear", "linear")
  local font = love.graphics.newFont(12)
  love.graphics.setFont(font)
  if love.window and love.window.setFullscreen then
    pcall(love.window.setFullscreen, true, "desktop")
  end
  recalc_viewport()
  sentry.init()
  app.init()
end

local orig_errorhandler = love.errorhandler
function love.errorhandler(msg)
  local tb = (debug and debug.traceback) and debug.traceback("", 2) or ""
  pcall(sentry.capture_error, tostring(msg or "Crash"), { traceback = tb:sub(1, 1200) })
  if orig_errorhandler then return orig_errorhandler(msg) end
end

function love.resize()
  recalc_viewport()
end

function love.update(dt)
  app.update(math.min(0.05, dt))
end

function love.draw()
  local mx, my = last_vx, last_vy
  if love.mouse and love.mouse.getPosition then
    mx, my = to_virtual(love.mouse.getPosition())
  end
  love.graphics.clear(0.08, 0.11, 0.18, 1)
  love.graphics.push()
  love.graphics.translate(offset_x, offset_y)
  love.graphics.scale(scale, scale)
  app.draw(mx, my, full_x, full_y, full_w, full_h)
  love.graphics.pop()
end

function love.mousepressed(x, y, button, istouch)
  if istouch then return end
  local vx, vy = to_virtual(x, y)
  last_vx, last_vy = vx, vy
  app.mousepressed(vx, vy, button)
end

function love.mousemoved(x, y, _, _, istouch)
  if istouch then return end
  local vx, vy = to_virtual(x, y)
  last_vx, last_vy = vx, vy
  if app.mousemoved then app.mousemoved(vx, vy) end
end

function love.mousereleased(x, y, button, istouch)
  if istouch then return end
  local vx, vy = to_virtual(x, y)
  last_vx, last_vy = vx, vy
  if app.mousereleased then app.mousereleased(vx, vy, button) end
end

-- Native Android multi-touch forwarded cleanly into virtual pointer coords
function love.touchpressed(_, x, y)
  local vx, vy = to_virtual(x, y)
  last_vx, last_vy = vx, vy
  app.mousepressed(vx, vy, 1)
end

function love.touchmoved(_, x, y)
  local vx, vy = to_virtual(x, y)
  last_vx, last_vy = vx, vy
  if app.mousemoved then app.mousemoved(vx, vy) end
end

function love.touchreleased(_, x, y)
  local vx, vy = to_virtual(x, y)
  last_vx, last_vy = vx, vy
  if app.mousereleased then app.mousereleased(vx, vy, 1) end
end

function love.keypressed(key)
  -- Android hardware Back button maps to "acback" or "escape"
  if key == "acback" then key = "escape" end
  app.keypressed(key)
end

function love.textinput(t)
  if app.textinput then app.textinput(t) end
end

function love.gamepadpressed(_, button)
  if button == "a" then app.keypressed("space")
  elseif button == "start" then app.keypressed("return")
  elseif button == "b" or button == "back" then app.keypressed("escape")
  elseif button == "y" then app.keypressed("c")
  elseif button == "x" then app.keypressed("s")
  elseif button == "leftshoulder" then app.keypressed("1")
  elseif button == "rightshoulder" then app.keypressed("3")
  end
end

function love.wheelmoved(_, y)
  if app.wheelmoved then app.wheelmoved(y) end
end
