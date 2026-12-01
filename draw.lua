-- Cuts tileset.png into pieces and draws cards with them.

local Layout = require "layout"

local Draw = {}

local tiles, quads

function Draw.load()
	tiles = love.graphics.newImage("tileset.png")
	tiles:setFilter("linear", "linear")
	local w, h = tiles:getDimensions()
	local function quad(x, y, qw, qh) return love.graphics.newQuad(x, y, qw, qh, w, h) end
	quads = {
		front = quad(280, 281, 240, 331),
		back = quad(560, 281, 240, 331),
		-- big suit symbol for each suit, in Deck.suits order
		big = {
			quad(0, 281, 140, 140),     -- heart
			quad(0, 420, 140, 140),     -- diamond
			quad(140, 281, 140, 140),   -- spade
			quad(140, 420, 139.5, 139.5), -- clover
		},
		-- small corner label: one row per suit, one column per rank
		small = {},
	}
	for suit = 1, 4 do
		quads.small[suit] = {}
		for rank = 1, 13 do
			quads.small[suit][rank] = quad((rank - 1) * 70, (suit - 1) * 70, 69, 69)
		end
	end
end

function Draw.card(card, x, y)
	if card.up then
		love.graphics.draw(tiles, quads.front, x, y)
		love.graphics.draw(tiles, quads.small[card.suit][card.rank], x + 10, y + 10)
		love.graphics.draw(tiles, quads.big[card.suit], x + 97.36, y + 190.83)
	else
		love.graphics.draw(tiles, quads.back, x, y)
	end
end

-- shadow under dragged cards; extra is how much taller a dragged run is
function Draw.shadow(x, y, extra)
	love.graphics.setColor(0, 0, 0, 0.3)
	love.graphics.rectangle("fill", x + 12, y + 16, Layout.cardW - 4, Layout.cardH - 4 + (extra or 0), 15, 15)
	love.graphics.setColor(1, 1, 1)
end

-- soft glow on the slot the dragged card would drop into
function Draw.highlight(x, y)
	love.graphics.setColor(1, 0.9, 0.4, 0.8)
	love.graphics.setLineWidth(6)
	love.graphics.rectangle("line", x - 4, y - 4, Layout.cardW + 4, Layout.cardH + 4, 18, 18)
	love.graphics.setColor(1, 1, 1)
end

return Draw
