-- Klondike solitaire for LÖVE 11.
--
-- Controls:
--   drag cards with the left mouse button
--   click the stock (top right) to turn over cards
--   double-click or right-click a card to send it where it fits
--   U or Ctrl+Z undo, N new game, 3 switch draw-one / draw-three,
--   F11 fullscreen, Escape quit

local Game = require "game"
local Layout = require "layout"
local Draw = require "draw"

local game, board
local view = { scale = 1, x = 0, y = 0 }
local held        -- the cards being dragged
local lastClick = { time = -1 }
local autoTimer = 0
local celebration
local fonts = {}
local tools       -- test and screenshot helpers, only loaded when asked for
local touch = love.system.getOS() == "Android" or love.system.getOS() == "iOS"
local pointer = { x = 0, y = 0 }  -- last mouse or finger position
local buttons = {}

local function undo()
	held = nil
	if game:undo() then celebration = nil end
end

local function toggleDraw()
	game.drawCount = (game.drawCount == 1) and 3 or 1
end

local function updateView()
	-- on phones the status bar, notch and navigation bar can cover parts of
	-- the window, so everything is laid out inside the safe area
	local sx, sy, sw, sh = 0, 0, love.graphics.getDimensions()
	if love.window.getSafeArea then sx, sy, sw, sh = love.window.getSafeArea() end
	view.scale = math.min(sw / Layout.width, sh / Layout.height)
	local boardW = Layout.width * view.scale
	view.x = sx + (sw - boardW) / 2
	view.y = sy + (sh - Layout.height * view.scale) / 2

	-- Undo / New / Draw buttons: in a column beside the board on wide screens
	-- such as phones, otherwise along the bottom row
	local names = { "Undo", "New game", "Draw" }
	buttons = {}
	local free = sw - boardW
	fonts.buttonPos = free >= sh * 0.3 and "side" or "bottom"
	if fonts.buttonPos == "side" then
		local gap = sh * 0.04
		local bw = math.min(free - gap * 2, sh * 0.42)
		local bh = math.min(sh * 0.17, 160)
		view.x = sx + (sw - (boardW + gap + bw)) / 2
		local bx = view.x + boardW + gap
		local top = sy + (sh - (#names * bh + (#names - 1) * bh * 0.25)) / 2
		for i, name in ipairs(names) do
			buttons[i] = { name = name, x = bx, y = top + (i - 1) * bh * 1.25, w = bw, h = bh }
		end
		fonts.button = love.graphics.newFont(math.max(14, math.floor(bh * 0.3)))
	end
	fonts.hud = love.graphics.newFont(math.max(12, math.floor(34 * view.scale)))
	fonts.big = love.graphics.newFont(math.max(20, math.floor(110 * view.scale)))
	if fonts.buttonPos == "bottom" then
		local bh = math.max(28, 52 * view.scale)
		fonts.button = love.graphics.newFont(math.max(12, math.floor(bh * 0.45)))
		local x = view.x + (Layout.width - 40) * view.scale
		for i = #names, 1, -1 do
			local bw = fonts.button:getWidth(names[i] == "Draw" and "Draw 3" or names[i]) + bh
			x = x - bw
			buttons[i] = { name = names[i], x = x, y = view.y + 1378 * view.scale, w = bw, h = bh }
			x = x - bh * 0.3
		end
	end
end

local function buttonAt(x, y)
	for _, b in ipairs(buttons) do
		if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then return b end
	end
end

local function toBoard(x, y)
	return (x - view.x) / view.scale, (y - view.y) / view.scale
end

local function startCards()
	-- new cards come flying out of the stock
	local sx, sy = Layout.base.stock[1], Layout.base.stock[2]
	for _, pile in pairs(game.piles) do
		for _, card in ipairs(pile) do card.x, card.y = sx, sy end
	end
end

local function newGame()
	game:newGame()
	held, celebration = nil, nil
	Layout.place(game)
	startCards()
end

function love.load(args)
	love.graphics.setDefaultFilter("linear", "linear")
	board = love.graphics.newImage("background.png")
	Draw.load()
	updateView()
	game = Game.new(love.math.random, 1)
	newGame()
	for _, a in ipairs(args or {}) do
		if a == "--test" or a == "--shot" then tools = require "tools" end
	end
	if tools then
		tools.start(args, game, {
			newGame = newGame,
			hold = function(id, index, x, y) held = { from = id, index = index, grabX = 0, grabY = 0, fakeX = x, fakeY = y } end,
		})
	end
end

function love.resize()
	updateView()
end

----------------------------------------------------------------------
-- winning: the cards bounce off the ace slots

local function updateCelebration(dt)
	local c = celebration
	c.timer = c.timer - dt
	if c.timer <= 0 and c.next < 52 then
		c.timer = 0.12
		local f = (c.next % 4) + 1
		local card = game.piles["f" .. f][13 - math.floor(c.next / 4)]
		c.next = c.next + 1
		if card then
			local dir = (love.math.random() < 0.5) and -1 or 1
			c.cards[#c.cards + 1] = {
				card = card, x = card.tx, y = card.ty,
				vx = dir * love.math.random(250, 650), vy = -love.math.random(0, 600),
			}
		end
	end
	for i = #c.cards, 1, -1 do
		local b = c.cards[i]
		b.vy = b.vy + 2400 * dt
		b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
		if b.y + Layout.cardH > Layout.height then
			b.y = Layout.height - Layout.cardH
			b.vy = -b.vy * 0.78
		end
		if b.x < -Layout.cardW or b.x > Layout.width then table.remove(c.cards, i) end
	end
end

----------------------------------------------------------------------

function love.update(dt)
	dt = math.min(dt, 1 / 20)
	if game.moves > 0 and not game.won then game.time = game.time + dt end

	if not held and game:canAutoFinish() then
		autoTimer = autoTimer - dt
		if autoTimer <= 0 then
			autoTimer = 0.09
			game:autoStep()
		end
	end
	if game.won and not celebration then celebration = { cards = {}, timer = 0.6, next = 0 } end
	if celebration then updateCelebration(dt) end

	Layout.place(game)
	-- every card glides toward where it belongs
	local k = 1 - math.exp(-dt * 14)
	for _, pile in pairs(game.piles) do
		for _, card in ipairs(pile) do
			card.x = card.x + (card.tx - card.x) * k
			card.y = card.y + (card.ty - card.y) * k
		end
	end
	if held then
		local mx, my = toBoard(pointer.x, pointer.y)
		if held.fakeX then mx, my = held.fakeX, held.fakeY end
		local pile = game.piles[held.from]
		for i = held.index, #pile do
			pile[i].x = mx - held.grabX
			pile[i].y = my - held.grabY + (i - held.index) * Layout.fanUp
		end
	end
	if tools then tools.update(dt) end
end

----------------------------------------------------------------------
-- mouse and keys

local function autoMove(id, index, foundationOnly)
	local target = game:bestTarget(id, index)
	if target and (not foundationOnly or target:sub(1, 1) == "f") then
		game:move(id, index, target)
	end
end

function love.mousemoved(x, y)
	pointer.x, pointer.y = x, y
end

function love.mousepressed(x, y, button)
	pointer.x, pointer.y = x, y
	local b = button == 1 and buttonAt(x, y)
	if b then
		if b.name == "Undo" then undo()
		elseif b.name == "New game" then newGame()
		else toggleDraw() end
		return
	end
	if game.won then
		if button == 1 then newGame() end
		return
	end
	local bx, by = toBoard(x, y)
	local id, index = Layout.hit(game, bx, by)
	if not id then return end

	if button == 2 then
		if index then autoMove(id, index, true) end
		return
	end
	if button ~= 1 then return end

	if id == "stock" then
		game:drawStock()
		return
	end
	if not index then return end

	local now = love.timer.getTime()
	if lastClick.id == id and lastClick.index == index and now - lastClick.time < 0.4 then
		lastClick.time = -1
		autoMove(id, index)
		return
	end
	lastClick.id, lastClick.index, lastClick.time = id, index, now

	if game:canPickUp(id, index) then
		local card = game.piles[id][index]
		held = { from = id, index = index, grabX = bx - card.tx, grabY = by - card.ty }
	end
end

function love.mousereleased(x, y, button)
	if button ~= 1 or not held then return end
	local card = game.piles[held.from][held.index]
	local target = Layout.dropTarget(game, held.from, held.index, card.x, card.y)
	if target then game:move(held.from, held.index, target) end
	-- if the move was not allowed the cards glide back on their own
	held = nil
end

function love.keypressed(key)
	local ctrl = love.keyboard.isDown("lctrl", "rctrl")
	if key == "escape" then
		love.event.quit()
	elseif key == "n" then
		newGame()
	elseif key == "u" or (ctrl and key == "z") then
		undo()
	elseif key == "3" then
		toggleDraw()
	elseif key == "f11" then
		love.window.setFullscreen(not love.window.getFullscreen())
	end
end

----------------------------------------------------------------------
-- drawing

local function isMoving(card)
	return math.abs(card.x - card.tx) > 1 or math.abs(card.y - card.ty) > 1
end

local function clock()
	local secs = math.floor(game.time)
	return string.format("%d:%02d", math.floor(secs / 60), secs % 60)
end

local function drawHud()
	local s = view.scale
	local text = string.format("Moves %d     Time %s     Draw %d", game.moves, clock(), game.drawCount)
	local help = touch and "Double-tap a card to send it" or "Double-click to send a card"
	love.graphics.setFont(fonts.hud)
	local y = view.y + 1385 * s
	love.graphics.setColor(1, 1, 1, 0.85)
	love.graphics.print(text, view.x + 40 * s, y)
	local left = buttons[1] and buttons[1].x or view.x + (Layout.width - 40) * s
	local hx = (fonts.buttonPos == "side") and view.x + (Layout.width - 40) * s or left - 30 * s
	if hx - fonts.hud:getWidth(help) > view.x + 40 * s + fonts.hud:getWidth(text) + 30 * s then
		love.graphics.setColor(1, 1, 1, 0.5)
		love.graphics.print(help, hx - fonts.hud:getWidth(help), y)
	end
	love.graphics.setFont(fonts.button)
	for _, b in ipairs(buttons) do
		local label = b.name == "Draw" and ("Draw " .. (game.drawCount == 1 and 3 or 1)) or b.name
		love.graphics.setColor(0, 0, 0, 0.35)
		love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, b.h * 0.2, b.h * 0.2)
		love.graphics.setColor(1, 1, 1, 0.75)
		love.graphics.rectangle("line", b.x, b.y, b.w, b.h, b.h * 0.2, b.h * 0.2)
		love.graphics.print(label, b.x + (b.w - fonts.button:getWidth(label)) / 2, b.y + (b.h - fonts.button:getHeight()) / 2)
	end
	love.graphics.setColor(1, 1, 1)
end

local function drawWin()
	local w, h = love.graphics.getDimensions()
	local msg = "You win!"
	local sub = string.format("%d moves in %s  —  " .. (touch and "tap" or "click or press N") .. " to play again", game.moves, clock())
	love.graphics.setFont(fonts.big)
	local tx, ty = (w - fonts.big:getWidth(msg)) / 2, h * 0.42
	local panelW = math.max(fonts.big:getWidth(msg), fonts.hud:getWidth(sub)) + 80 * view.scale
	local panelH = fonts.big:getHeight() + fonts.hud:getHeight() + 60 * view.scale
	love.graphics.setColor(0, 0.1, 0.06, 0.85)
	love.graphics.rectangle("fill", (w - panelW) / 2, ty - 20 * view.scale, panelW, panelH, 20, 20)
	love.graphics.setColor(0, 0, 0, 0.5)
	love.graphics.print(msg, tx + 4, ty + 4)
	love.graphics.setColor(1, 0.9, 0.4)
	love.graphics.print(msg, tx, ty)
	love.graphics.setFont(fonts.hud)
	love.graphics.setColor(1, 1, 1)
	love.graphics.print(sub, (w - fonts.hud:getWidth(sub)) / 2, ty + fonts.big:getHeight() + 10)
end

function love.draw()
	love.graphics.clear(0.0, 0.17, 0.11)
	love.graphics.push()
	love.graphics.translate(view.x, view.y)
	love.graphics.scale(view.scale)
	love.graphics.setColor(1, 1, 1)
	love.graphics.draw(board, 0, 0)

	-- cards still gliding are drawn last so they pass over the others
	local moving = {}
	for _, id in ipairs(Game.pileIds) do
		local pile = game.piles[id]
		for i, card in ipairs(pile) do
			local isHeld = held and id == held.from and i >= held.index
			if not isHeld then
				if isMoving(card) then
					moving[#moving + 1] = card
				elseif id ~= "stock" or i == #pile then
					Draw.card(card, card.x, card.y)
				end
			end
		end
	end
	for _, card in ipairs(moving) do Draw.card(card, card.x, card.y) end

	if held then
		local pile = game.piles[held.from]
		local top = pile[held.index]
		local target = Layout.dropTarget(game, held.from, held.index, top.x, top.y)
		if target then
			local tp = game.piles[target]
			local t = tp[#tp]
			if t then Draw.highlight(t.tx, t.ty) else Draw.highlight(Layout.slotRect(target)) end
		end
		Draw.shadow(top.x, top.y, (#pile - held.index) * Layout.fanUp)
		for i = held.index, #pile do Draw.card(pile[i], pile[i].x, pile[i].y) end
	end

	if celebration then
		for _, b in ipairs(celebration.cards) do Draw.card(b.card, b.x, b.y) end
	end
	love.graphics.pop()

	drawHud()
	if game.won then drawWin() end
end
