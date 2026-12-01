-- The 52 cards and the shuffle.
-- Suits are in the same order as the rows of tileset.png.

local Deck = {}

Deck.suits = { "heart", "diamond", "spade", "clover" }
Deck.ranks = {
	"ace", "two", "three", "four", "five", "six", "seven",
	"eight", "nine", "ten", "jack", "queen", "king"
}

-- hearts and diamonds are red, spades and clovers are black
function Deck.isRed(card)
	return card.suit <= 2
end

function Deck.new()
	local deck = {}
	for suit = 1, 4 do
		for rank = 1, 13 do
			deck[#deck + 1] = { suit = suit, rank = rank, up = false }
		end
	end
	return deck
end

-- Fisher-Yates shuffle: every order of the deck is equally likely.
-- random(n) must return a whole number from 1 to n.
function Deck.shuffle(deck, random)
	for i = #deck, 2, -1 do
		local j = random(i)
		deck[i], deck[j] = deck[j], deck[i]
	end
	return deck
end

function Deck.name(card)
	return Deck.ranks[card.rank] .. " of " .. Deck.suits[card.suit] .. "s"
end

return Deck
