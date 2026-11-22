function love.conf(t)
  t.identity = "spinkeep"
  t.version = "11.4"
  t.window.title = "SPIN KEEP — 스핀 킵"
  t.window.width = 1280
  t.window.height = 720
  t.window.resizable = true
  t.window.minwidth = 960
  t.window.minheight = 540
  t.window.highdpi = true
  t.window.msaa = 4
  t.modules.joystick = false
  t.modules.physics = false
  t.modules.video = false
end
