-- Game state: the 13 piles, moves, undo and winning.
-- This file does not draw anything, so it can be tested on its own.

local Deck = require "deck"
local Rules = require "rules"

local Game = {}
Game.__index = Game

Game.pileIds = { "stock", "waste", "f1", "f2", "f3", "f4",
	"t1", "t2", "t3", "t4", "t5", "t6", "t7" }

local MAX_UNDO = 500

function Game.new(random, drawCount)
	local self = setmetatable({}, Game)
	self.random = random or math.random
	self.drawCount = drawCount or 1
	self:newGame()
	return self
end

function Game:newGame()
	local deck = Deck.shuffle(Deck.new(), self.random)
	self.piles = {}
	for _, id in ipairs(Game.pileIds) do self.piles[id] = {} end
	-- deal 1 to 7 cards into the rows; only the last card of each row is face up
	local n = 1
	for col = 1, 7 do
		local row = self.piles["t" .. col]
		for i = 1, col do
			local card = deck[n]
			n = n + 1
			card.up = (i == col)
			row[#row + 1] = card
		end
	end
	for i = n, #deck do
		deck[i].up = false
		table.insert(self.piles.stock, deck[i])
	end
	self.history = {}
	self.moves = 0
	self.time = 0
	self.won = false
end

-- Undo works by saving which cards were in each pile and which way up.
function Game:save()
	local snap = { moves = self.moves, piles = {} }
	for id, pile in pairs(self.piles) do
		local copy = {}
		for i, card in ipairs(pile) do copy[i] = { card, card.up } end
		snap.piles[id] = copy
	end
	self.history[#self.history + 1] = snap
	if #self.history > MAX_UNDO then table.remove(self.history, 1) end
end

function Game:undo()
	local snap = table.remove(self.history)
	if not snap then return false end
	for id, copy in pairs(snap.piles) do
		local pile = {}
		for i, entry in ipairs(copy) do
			entry[1].up = entry[2]
			pile[i] = entry[1]
		end
		self.piles[id] = pile
	end
	self.moves = snap.moves
	self.won = false
	return true
end

function Game:canPickUp(id, index)
	return Rules.canPickUp(id, self.piles[id], index)
end

function Game:canMove(fromId, index, toId)
	if fromId == toId or not self:canPickUp(fromId, index) then return false end
	local from = self.piles[fromId]
	local cards = {}
	for i = index, #from do cards[#cards + 1] = from[i] end
	return Rules.canDrop(cards, toId, self.piles[toId])
end

-- Moves pile[index] and everything on top of it. Returns true if it moved.
function Game:move(fromId, index, toId)
	if not self:canMove(fromId, index, toId) then return false end
	self:save()
	local from, to = self.piles[fromId], self.piles[toId]
	for i = index, #from do to[#to + 1] = from[i] end
	for i = #from, index, -1 do from[i] = nil end
	-- turn over the card that was underneath
	local top = from[#from]
	if top and Rules.kind(fromId) == "tableau" then top.up = true end
	self.moves = self.moves + 1
	self:checkWin()
	return true
end

-- Click on the stock: turn over 1 (or 3) cards, or put the waste back.
function Game:drawStock()
	local stock, waste = self.piles.stock, self.piles.waste
	if #stock == 0 and #waste == 0 then return false end
	self:save()
	if #stock == 0 then
		for i = #waste, 1, -1 do
			waste[i].up = false
			stock[#stock + 1] = waste[i]
			waste[i] = nil
		end
	else
		for _ = 1, math.min(self.drawCount, #stock) do
			local card = table.remove(stock)
			card.up = true
			waste[#waste + 1] = card
		end
	end
	self.moves = self.moves + 1
	return true
end

-- Where should a double-clicked card go? Ace slots first, then a row
-- that has cards in it, then an empty row.
function Game:bestTarget(fromId, index)
	if not self:canPickUp(fromId, index) then return nil end
	for i = 1, 4 do
		if self:canMove(fromId, index, "f" .. i) then return "f" .. i end
	end
	local empty
	for i = 1, 7 do
		local id = "t" .. i
		if self:canMove(fromId, index, id) then
			-- moving a king from one empty row to another does nothing
			if #self.piles[id] > 0 then return id end
			if not (Rules.kind(fromId) == "tableau" and index == 1) then empty = empty or id end
		end
	end
	return empty
end

-- When every card is face up and the stock is used up, the game can finish itself.
function Game:canAutoFinish()
	if self.won or #self.piles.stock > 0 or #self.piles.waste > 0 then return false end
	for i = 1, 7 do
		for _, card in ipairs(self.piles["t" .. i]) do
			if not card.up then return false end
		end
	end
	return true
end

-- Puts one card onto an ace slot. Returns true if one moved.
function Game:autoStep()
	local sources = { "waste", "t1", "t2", "t3", "t4", "t5", "t6", "t7" }
	for _, id in ipairs(sources) do
		local pile = self.piles[id]
		if #pile > 0 then
			for f = 1, 4 do
				if self:move(id, #pile, "f" .. f) then return true end
			end
		end
	end
	return false
end

function Game:checkWin()
	for i = 1, 4 do
		if #self.piles["f" .. i] ~= 13 then return false end
	end
	self.won = true
	return true
end

return Game
