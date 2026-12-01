function love.conf(t)
	t.identity = "klondike"
	t.window.title = "Klondike"
	t.window.width = 1024
	t.window.height = 768
	t.window.resizable = true
	t.window.minwidth = 480
	t.window.minheight = 360
	t.modules.joystick = false
	t.modules.physics = false
end
