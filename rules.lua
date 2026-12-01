-- Klondike rules. Pile ids are "stock", "waste", "f1".."f4" (the ace
-- slots) and "t1".."t7" (the rows).

local Deck = require "deck"

local Rules = {}

function Rules.kind(id)
	local first = id:sub(1, 1)
	if first == "f" then return "foundation" end
	if first == "t" then return "tableau" end
	return id
end

-- Can this run of cards be picked up from pile[index] onwards?
function Rules.canPickUp(id, pile, index)
	local card = pile[index]
	if not card or not card.up then return false end
	local kind = Rules.kind(id)
	if kind == "stock" then return false end
	if kind ~= "tableau" then return index == #pile end
	-- a run must go down by one and alternate colours
	for i = index + 1, #pile do
		local above, below = pile[i - 1], pile[i]
		if below.rank ~= above.rank - 1 or Deck.isRed(below) == Deck.isRed(above) then
			return false
		end
	end
	return true
end

-- Ace slots build up from ace to king in one suit, one card at a time.
function Rules.canFoundation(cards, pile)
	if #cards ~= 1 then return false end
	local card, top = cards[1], pile[#pile]
	if not top then return card.rank == 1 end
	return card.suit == top.suit and card.rank == top.rank + 1
end

-- Rows build down in alternating colours; only a king goes in an empty row.
function Rules.canTableau(cards, pile)
	local card, top = cards[1], pile[#pile]
	if not top then return card.rank == 13 end
	return top.up and card.rank == top.rank - 1 and Deck.isRed(card) ~= Deck.isRed(top)
end

function Rules.canDrop(cards, id, pile)
	local kind = Rules.kind(id)
	if kind == "foundation" then return Rules.canFoundation(cards, pile) end
	if kind == "tableau" then return Rules.canTableau(cards, pile) end
	return false
end

return Rules
