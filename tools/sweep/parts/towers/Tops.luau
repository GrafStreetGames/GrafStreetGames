--!strict
-- Roofs and the two low types: masts, the DECK's open sign frame, the CRATE's boxes, the round tower.
local r = require("@lune/roblox")

local Frame = require("../../frame")
local Look = require("../../look")
local Name = require("./Name")
local Skin = require("./Skin")

local CF, Angles = r.CFrame.new, r.CFrame.Angles

local Tops = {}

-- Two masts on one side of a flat head.
function Tops.masts(put: Skin.Put, col: Skin.Column, T: number)
	local x0, x1 = col.span(col.front)
	local at = (x0 + x1) / 2
	for _, m in { { at - 5, 30 }, { at + 3, 22 } } do
		put("mast", m[1], T, col.front + 8, m[1] + 0.8, T + m[2], col.front + 8.8, "steel")
	end
end

-- A lattice mast 40 high: two uprights and rungs.
function Tops.lattice(put: Skin.Put, col: Skin.Column, T: number)
	local x0, x1 = col.span(col.front)
	local at, z = (x0 + x1) / 2, col.front + 14
	for _, x in { at - 3, at + 2 } do
		put("mast", x, T, z, x + 1, T + 40, z + 1, "steel")
	end
	for y = T + 8, T + 40, 8 do
		put("mast rung", at - 2, y - 0.6, z + 0.2, at + 2, y, z + 0.8, "steel", { shadow = false })
	end
end

-- A low roof: a slab that hangs over, a parapet and an open sign frame on legs, which the low sun shines through.
function Tops.deck(
	k: any,
	lot: any,
	cols: { Skin.Column },
	company: string,
	capIn: number,
	capOut: number,
	count: { n: number }
)
	local din, dout = math.min(8, capIn), math.min(8, capOut)
	for _, col in cols do
		local put = Skin.put(k, lot, col, count)
		local mid = (col.front + col.back) / 2
		for _, half in
			{ { col.front - din, mid, col.front - din }, { mid, col.back + dout, col.back + dout } }
		do
			local x0, x1 = col.span(half[3])
			put("roof slab", x0, 70, half[1], x1, 73, half[2], "deep")
		end
		for _, z in { col.front - din, col.back + dout - 1 } do
			local x0, x1 = col.span(z)
			put("parapet", x0, 73, z, x1, 74, z + 1, "steel", { shadow = false })
		end
	end
	local col = cols[math.ceil(#cols / 2)]
	local put = Skin.put(k, lot, col, count)
	local z = col.front - din + 5
	-- In pairs at the two ends, so that the middle of the roof looks out freely.
	for _, x in { -28, -23, 21, 26 } do
		put("leg", x, 73, z, x + 2, 101, z + 2, "steel")
	end
	for _, y in { 85, 99 } do
		put("frame", -29, y, z + 0.5, 29, y + 1, z + 1.5, "steel")
	end
	-- The tubes hang in front of the frame's bars; nothing closes the frame.
	local face = col.frame * CF(0, 0, z)
	local scale = math.min(1, 52 / ((#company - 1) * 9.6 + 8))
	Name.level(
		k,
		face,
		`{lot.id}/signs`,
		company,
		0,
		92 - 5 * scale,
		scale,
		Look.companies[company].tube,
		count,
		false
	)
end

-- A box hung on a low front: one wide window, lit (a real room) or dark.
local function crateBox(
	put: Skin.Put,
	x0: number,
	x1: number,
	y: number,
	face: number,
	back: number,
	s: number,
	colour: string,
	lit: boolean
)
	local function box(name, a, y0, z0, b, y1, z1, c, more)
		put(name, a, y0, math.min(z0, z1), b, y1, math.max(z0, z1), c, more)
	end
	box("box", x0, y, face, x1, y + 3, back, colour)
	box("box", x0, y + 11, face, x1, y + 14, back, colour)
	for _, x in { x0, x1 - 2 } do
		box("box", x, y + 3, face, x + 2, y + 11, back, colour)
	end
	box("box under", x0, y - 0.5, face, x1, y, back, "deep", { shadow = false })
	if lit then
		box("room back", x0 + 2, y + 3, face + s * 3, x1 - 2, y + 11, back, "room", { shadow = false })
		box("room lamp", x0 + 4, y + 10.6, face + s * 1, x1 - 4, y + 10.9, face + s * 2.4, "lamp", {
			solid = false,
			shadow = false,
		})
		box(
			"window",
			x0 + 2,
			y + 3,
			face + s * 0.3,
			x1 - 2,
			y + 11,
			face + s * 0.5,
			"clear",
			{ shadow = false }
		)
		local m = (x0 + x1) / 2
		box(
			"mullion",
			m - 0.2,
			y + 3,
			face + s * 0.1,
			m + 0.2,
			y + 11,
			face + s * 0.6,
			"deep",
			{ shadow = false }
		)
	else
		box("window", x0 + 2, y + 3, face + s * 0.8, x1 - 2, y + 11, back, "glass", { shadow = false })
	end
end

function Tops.crate(
	k: any,
	lot: any,
	cols: { Skin.Column },
	company: string,
	T: number,
	capIn: number,
	capOut: number,
	count: { n: number },
	random: () -> number
)
	local wall = if random() < 0.5 then "rust" else "steel"
	local boxes = if wall == "rust" then "stone" else "ochre"
	local body = T - 24
	local n = #cols
	local rooms = 0
	for i, col in cols do
		Skin.mass(k, lot, count, { col = col, y0 = 71, y1 = body, din = -4, dout = -4, colour = wall })
		local put = Skin.put(k, lot, col, count)
		local upper = i <= math.ceil(n / 2)
		if upper then
			Skin.mass(k, lot, count, {
				col = col,
				y0 = body,
				y1 = T,
				din = -10,
				dout = -10,
				colour = wall,
				slots = { step = 8, high = 2.4 },
			})
		else
			put("roof slab", -10, body, col.front, 10, body + 0.6, col.back - 6, "deep")
		end
		-- Every other column carries boxes, at two depths in turn.
		if i % 2 == 1 then
			local turn = 0
			for y = 74 + (i % 4) * 5, body - 16, 26 do
				turn += 1
				local d = if turn % 2 == 1 then 2 else 6
				local x0, x1 = col.span(col.front)
				local wide = math.clamp(x1 - x0 - 4, 14, 20)
				for _, side in { "in", "out" } do
					local s = if side == "in" then 1 else -1
					local face = if side == "in"
						then col.front - math.min(d, capIn)
						else col.back + math.min(d, capOut)
					local back = if side == "in" then col.front + 4 else col.back - 4
					local lit = rooms < 3 and random() < 0.4
					if lit then
						rooms += 1
					end
					crateBox(put, -wide / 2, wide / 2, y, face, back, s, boxes, lit)
				end
			end
		end
	end
	-- One picture sign on the roof's edge and a water tank on legs.
	local col = cols[n]
	local face = col.frame * CF(0, 0, col.front + 2)
	Name.mark(
		k,
		face,
		`{lot.id}/signs`,
		Look.companies[company].mark,
		0,
		body + 9,
		14,
		Look.companies[company].tube,
		count
	)
	local put = Skin.put(k, lot, col, count)
	local z = col.back - 26
	for _, x in { -6, 4.8 } do
		for _, dz in { 0, 12.8 } do
			put("leg", x, body, z + dz, x + 1.2, body + 6, z + dz + 1.2, "deep")
		end
	end
	put("tank", -7, body + 6, z, 7, body + 18, z + 14, "steel")
end

-- The round tower: rings of two colours, each two crossed pairs of slabs (an octagon).
function Tops.round(k: any, lot: any, company: string, T: number, count: { n: number })
	local centre = CF(lot.c[1], 0, lot.c[2])
	local function ring(y0: number, y1: number, radius: number, colour: string)
		local c = Look.colours[colour]
		local side = 2 * radius * math.tan(math.pi / 8)
		for i = 0, 3 do
			count.n += 1
			Frame.put(k, centre * Angles(0, i * math.pi / 4, 0), `{lot.id}/1`)(
				"ring",
				-side / 2,
				y0,
				-radius,
				side / 2,
				y1,
				radius,
				c.rgb,
				{ material = c.material, shine = c.shine }
			)
		end
	end
	ring(70, 84, lot.r - 6, "deep")
	local y, i = 84, 0
	while y < T - 1 do
		local top = math.min(T, y + 42)
		ring(y, top - 4, lot.r, if i % 2 == 0 then "steel" else "coal")
		ring(top - 4, top, lot.r - 4, "deep")
		y, i = top, i + 1
	end
	local face = centre * CF(0, 0, -lot.r - 0.5)
	Name.upright(k, face, `{lot.id}/signs`, company, 0, 96, 1, Look.companies[company].tube, count)
end

return Tops
