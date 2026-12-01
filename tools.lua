-- Developer helpers. Not used in normal play.
--   love . --test         check the rules by playing hundreds of games with a bot
--   love . --shot DIR     save screenshots of a few game states into DIR
--                         (add --size 1170x540 for a phone-shaped window)

local Game = require "game"
local Rules = require "rules"
local Deck = require "deck"

local Tools = {}

----------------------------------------------------------------------
-- a simple greedy player

local function anyToFoundation(g)
	for _, id in ipairs({ "waste", "t1", "t2", "t3", "t4", "t5", "t6", "t7" }) do
		local pile = g.piles[id]
		for f = 1, 4 do
			if #pile > 0 and g:move(id, #pile, "f" .. f) then return true end
		end
	end
	return false
end

local function usefulRowMove(g)
	for a = 1, 7 do
		local from = g.piles["t" .. a]
		for i = 1, #from do
			-- only move a run if it uncovers a card or empties a row for a king
			local frees = (i > 1 and not from[i - 1].up) or (i == 1 and from[i].rank ~= 13)
			if frees and g:canPickUp("t" .. a, i) then
				for b = 1, 7 do
					if b ~= a and g:move("t" .. a, i, "t" .. b) then return true end
				end
			end
		end
	end
	return false
end

local function wasteToRow(g)
	local w = g.piles.waste
	if #w == 0 then return false end
	for b = 1, 7 do
		if g:move("waste", #w, "t" .. b) then return true end
	end
	return false
end

-- plays a whole game; check(g) runs after every move
function Tools.botGame(g, check)
	local idle = 0
	for _ = 1, 3000 do
		if g.won then return true end
		local moved = anyToFoundation(g) or usefulRowMove(g) or wasteToRow(g)
		if moved then
			idle = 0
		else
			if not g:drawStock() then return false end
			idle = idle + 1
			if idle > 60 then return false end
		end
		if check then check(g) end
	end
	return g.won
end

----------------------------------------------------------------------
-- tests

local failures, checks = 0, 0
local function expect(ok, msg)
	checks = checks + 1
	if not ok then
		failures = failures + 1
		print("FAIL: " .. msg)
	end
end

local function invariants(g)
	local seen, count = {}, 0
	for id, pile in pairs(g.piles) do
		for i, c in ipairs(pile) do
			local key = c.suit * 100 + c.rank
			expect(not seen[key], "card twice: " .. Deck.name(c))
			seen[key] = true
			count = count + 1
			local kind = Rules.kind(id)
			if kind == "foundation" then
				expect(c.rank == i and c.suit == pile[1].suit, "bad ace slot " .. id)
			elseif kind == "tableau" then
				if i == #pile then expect(c.up, "top of " .. id .. " is face down") end
				if i > 1 and pile[i - 1].up then
					expect(c.up and Rules.canTableau({ c }, { pile[i - 1] }), "bad run in " .. id)
				end
			elseif kind == "waste" then
				expect(c.up, "face-down card in waste")
			else
				expect(not c.up, "face-up card in stock")
			end
		end
	end
	expect(count == 52, "card count is " .. count)
end

local function snapshot(g)
	local parts = {}
	for _, id in ipairs(Game.pileIds) do
		local p = { id }
		for _, c in ipairs(g.piles[id]) do p[#p + 1] = c.suit .. ":" .. c.rank .. (c.up and "u" or "d") end
		parts[#parts + 1] = table.concat(p, ",")
	end
	return table.concat(parts, "|") .. "#" .. g.moves
end

local function runTests()
	local rng = love.math.newRandomGenerator(12345)
	local function random(n) return rng:random(n) end

	-- the deal
	local g = Game.new(random, 1)
	invariants(g)
	expect(#g.piles.stock == 24, "stock should have 24 cards")
	for i = 1, 7 do expect(#g.piles["t" .. i] == i, "row " .. i .. " has wrong count") end

	-- the shuffle is fair: the ace of hearts lands in each spot about equally often
	local counts = {}
	for _ = 1, 52 * 400 do
		local d = Deck.shuffle(Deck.new(), random)
		for pos, c in ipairs(d) do
			if c.suit == 1 and c.rank == 1 then counts[pos] = (counts[pos] or 0) + 1 end
		end
	end
	local lo, hi = math.huge, 0
	for pos = 1, 52 do
		lo = math.min(lo, counts[pos] or 0)
		hi = math.max(hi, counts[pos] or 0)
	end
	expect(lo > 300 and hi < 500, ("shuffle uneven: %d..%d per spot"):format(lo, hi))

	-- rules
	local function card(suit, rank, up) return { suit = suit, rank = rank, up = up ~= false } end
	expect(Rules.canFoundation({ card(1, 1) }, {}), "ace on empty ace slot")
	expect(not Rules.canFoundation({ card(1, 2) }, {}), "two on empty ace slot")
	expect(Rules.canFoundation({ card(3, 2) }, { card(3, 1) }), "two of spades on ace of spades")
	expect(not Rules.canFoundation({ card(4, 2) }, { card(3, 1) }), "wrong suit on ace slot")
	expect(Rules.canTableau({ card(1, 12) }, { card(3, 13) }), "red queen on black king")
	expect(not Rules.canTableau({ card(2, 12) }, { card(1, 13) }), "red on red")
	expect(not Rules.canTableau({ card(1, 11) }, { card(3, 13) }), "skipping a rank")
	expect(Rules.canTableau({ card(4, 13) }, {}), "king on empty row")
	expect(not Rules.canTableau({ card(4, 12) }, {}), "queen on empty row")
	expect(not Rules.canPickUp("t1", { card(1, 5, false), card(3, 4) }, 1), "picking up a face-down card")
	expect(not Rules.canPickUp("waste", { card(1, 5), card(3, 4) }, 1), "picking up under the waste top")

	-- many bot games, with an undo check every few moves
	local wins, undoChecks = 0, 0
	for game = 1, 300 do
		g = Game.new(random, (game % 3 == 0) and 3 or 1)
		local n = 0
		local won = Tools.botGame(g, function(gg)
			invariants(gg)
			n = n + 1
			if n % 7 == 0 then
				local before = snapshot(gg)
				if gg:drawStock() then
					gg:undo()
					expect(snapshot(gg) == before, "undo did not restore the board")
					undoChecks = undoChecks + 1
				end
			end
		end)
		if not won and g:canAutoFinish() then
			while g:autoStep() do end
			won = g.won
		end
		if won then
			wins = wins + 1
			expect(g:checkWin(), "won flag without full ace slots")
			expect(not g:canAutoFinish(), "auto finish after winning")
		end
	end
	print(("bot won %d of 300 games; %d undo checks"):format(wins, undoChecks))
	expect(wins > 0, "the bot never won, so winning was never tested")

	-- undo all the way back to the deal
	g = Game.new(random, 1)
	local start = snapshot(g)
	Tools.botGame(g)
	while g:undo() do end
	expect(snapshot(g) == start, "undoing everything should give back the deal")

	print(("%d checks, %d failed"):format(checks, failures))
	love.event.quit(failures == 0 and 0 or 1)
end

----------------------------------------------------------------------
-- screenshots

local shot

function Tools.start(args, game, hooks)
	for i, a in ipairs(args) do
		if a == "--test" then
			runTests()
			return
		end
		if a == "--shot" then
			shot = { dir = args[i + 1] or ".", game = game, hooks = hooks, t = 0, step = 0 }
		end
		if a == "--size" then  -- e.g. --size 1170x540 to see a phone-shaped screen
			local w, h = (args[i + 1] or ""):match("^(%d+)x(%d+)$")
			if w then
				love.window.setMode(tonumber(w), tonumber(h), { resizable = true })
				love.resize()
			end
		end
	end
end

local function save(name)
	love.graphics.captureScreenshot(function(img)
		local f = assert(io.open(shot.dir .. "/" .. name .. ".png", "wb"))
		f:write(img:encode("png"):getString())
		f:close()
		print("saved " .. name)
	end)
end

-- each step: wait, set up a scene, then take a picture a bit later
local steps = {
	{ 1.5, function() save("1-deal") end },
	{ 0.1, function()
		local g = shot.game
		for _ = 1, 25 do
			if not (anyToFoundation(g) or usefulRowMove(g) or wasteToRow(g)) then g:drawStock() end
		end
	end },
	{ 1.2, function() save("2-midgame") end },
	{ 0.1, function()
		local g = shot.game
		for i = 7, 1, -1 do
			local pile = g.piles["t" .. i]
			for j = 1, #pile do
				if g:canPickUp("t" .. i, j) then
					shot.hooks.hold("t" .. i, j, pile[j].tx + 160, pile[j].ty + 120)
					return
				end
			end
		end
	end },
	{ 0.6, function() save("3-dragging") end },
	{ 0.1, function()
		love.mousereleased(0, 0, 1)
		local g = shot.game
		local rng = love.math.newRandomGenerator(7)
		repeat
			g.drawCount = 1
			g.random = function(n) return rng:random(n) end
			shot.hooks.newGame()
		until Tools.botGame(g)
		for _ = 1, 20 do g:undo() end
	end },
	{ 1.5, function() save("4-almost-done") end },
	{ 0.1, function() Tools.botGame(shot.game) end },
	{ 2.5, function() save("5-win") end },
	{ 0.2, function() love.event.quit() end },
}

function Tools.update(dt)
	if not shot then return end
	shot.t = shot.t + dt
	local s = steps[shot.step + 1]
	if s and shot.t >= s[1] then
		shot.t = 0
		shot.step = shot.step + 1
		s[2]()
	end
end

return Tools
