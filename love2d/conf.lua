-- LongLast - LÖVE2D 11.x Configuration
-- Android & Windows PC release 1.0.1 (versionCode 2); payment checkout is server-verified via Tebex.
function love.conf(t)
  t.identity = "fateforge_love2d"
  t.version = "11.5"
  t.console = false

  t.window.title = "LongLast"
  t.window.width = 1280
  t.window.height = 720
  t.window.minwidth = 640
  t.window.minheight = 360
  t.window.resizable = true
  t.window.fullscreen = true
  t.window.fullscreentype = "desktop"
  t.window.vsync = 1
  t.window.highdpi = true

  t.modules.audio = true
  t.modules.data = true
  t.modules.event = true
  t.modules.font = true
  t.modules.graphics = true
  t.modules.image = true
  t.modules.joystick = true
  t.modules.keyboard = true
  t.modules.math = true
  t.modules.mouse = true
  t.modules.sound = true
  t.modules.system = true
  t.modules.timer = true
  t.modules.touch = true
  t.modules.window = true

  -- Thread enabled for non-blocking background update checks
  t.modules.physics = false
  t.modules.thread = true
  t.modules.video = false
end
