function love.conf(t)
	t.identity = "klondike"
	t.window.title = "Klondike"
	t.window.width = 1024
	t.window.height = 768
	t.window.resizable = true
	t.window.minwidth = 480
	t.window.minheight = 360
	if love._os == "Android" or love._os == "iOS" then
		-- use the whole screen; the game keeps clear of the notch and bars
		t.window.fullscreen = true
	end
	t.modules.joystick = false
	t.modules.physics = false
end
