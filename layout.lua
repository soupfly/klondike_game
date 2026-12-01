-- Where everything sits on the 1920x1440 board (background.png).
-- All numbers are board pixels; main.lua scales the board to the window.

local Layout = {}

Layout.width, Layout.height = 1920, 1440
Layout.cardW, Layout.cardH = 240, 331

local TOP_Y, ROW_Y = 58.69, 421.83
local COLUMN_X = { 32.31, 301.98, 571.65, 841.32, 1110.99, 1380.66, 1650.33 }

Layout.base = {
	stock = { 1650.33, TOP_Y },
	waste = { 1245.83, TOP_Y },
}
for i = 1, 4 do Layout.base["f" .. i] = { COLUMN_X[i], TOP_Y } end
for i = 1, 7 do Layout.base["t" .. i] = { COLUMN_X[i], ROW_Y } end

-- gap between stacked cards in a row: small for face-down, big for face-up
Layout.fanDown, Layout.fanUp = 25, 80
-- rows squeeze together so the last card stays above the bottom text
local ROW_BOTTOM = 1370
-- in draw-three mode the top three waste cards fan out to the right
local WASTE_FAN = 45

function Layout.slotRect(id)
	local b = Layout.base[id]
	return b[1], b[2], Layout.cardW, Layout.cardH
end

-- Sets card.tx, card.ty (where each card wants to be) for every pile.
function Layout.place(game)
	for id, pile in pairs(game.piles) do
		local x, y = Layout.base[id][1], Layout.base[id][2]
		if id:sub(1, 1) == "t" then
			local gaps, total = {}, 0
			for i = 1, #pile - 1 do
				gaps[i] = pile[i].up and Layout.fanUp or Layout.fanDown
				total = total + gaps[i]
			end
			local room = ROW_BOTTOM - Layout.cardH - y
			local squeeze = (total > room) and room / total or 1
			for i, card in ipairs(pile) do
				card.tx, card.ty = x, y
				if gaps[i] then y = y + gaps[i] * squeeze end
			end
		elseif id == "waste" then
			local shown = (game.drawCount == 3) and 3 or 1
			local first = #pile - shown + 1
			for i, card in ipairs(pile) do
				card.tx, card.ty = x + math.max(0, i - first) * WASTE_FAN, y
			end
		else
			for _, card in ipairs(pile) do card.tx, card.ty = x, y end
		end
	end
end

local function inside(px, py, x, y, w, h)
	return px >= x and px < x + w and py >= y and py < y + h
end

-- Which card is under the point? Returns pile id and index, or the pile
-- id alone when the point is on an empty slot.
function Layout.hit(game, px, py)
	for id, pile in pairs(game.piles) do
		for i = #pile, 1, -1 do
			local card = pile[i]
			if inside(px, py, card.tx, card.ty, Layout.cardW, Layout.cardH) then
				return id, i
			end
		end
	end
	for id in pairs(game.piles) do
		if inside(px, py, Layout.slotRect(id)) then return id end
	end
	return nil
end

local function overlap(ax, ay, bx, by)
	local w = math.min(ax, bx) + Layout.cardW - math.max(ax, bx)
	local h = math.min(ay, by) + Layout.cardH - math.max(ay, by)
	if w <= 0 or h <= 0 then return 0 end
	return w * h
end

-- The pile a dragged card at (x, y) is dropped on: the one it covers most
-- out of the piles that allow it.
function Layout.dropTarget(game, fromId, index, x, y)
	local best, bestArea = nil, 0
	for id, pile in pairs(game.piles) do
		if game:canMove(fromId, index, id) then
			local top = pile[#pile]
			local tx, ty = Layout.base[id][1], Layout.base[id][2]
			if top then tx, ty = top.tx, top.ty end
			local area = overlap(x, y, tx, ty)
			if area > bestArea then best, bestArea = id, area end
		end
	end
	return best
end

return Layout
