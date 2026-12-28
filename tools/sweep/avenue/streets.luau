--!strict
-- Ground, roads, the two high roads and the foot bridges from radius 264 out. The wells stay open. No kerbs; paint is
-- 0.02 high.
local r = require("@lune/roblox")

local Frame = require("../frame")
local Layout = require("../layout")

local V, CF = r.Vector3, r.CFrame

local PAVE, STREET, PAINT = { 146, 142, 134 }, { 70, 72, 80 }, { 196, 160, 84 }
local GROUND, ROAD = 27.95, 27.98
local DECK, TRIM, DARK = { 92, 96, 104 }, { 150, 148, 142 }, { 58, 62, 72 }

local function inWell(list: { any }, x: number, z: number): boolean
	for _, w in list do
		local dx, dz = w.head[1] - w.foot[1], w.head[2] - w.foot[2]
		local long = math.sqrt(dx * dx + dz * dz)
		local u = ((x - w.foot[1]) * dx + (z - w.foot[2]) * dz) / long
		local v = ((z - w.foot[2]) * dx - (x - w.foot[1]) * dz) / long
		if u > 0 and u < long and math.abs(v) < 7 then
			return true
		end
	end
	return false
end

return function(k: any)
	local holes = Layout.wells()
	local edge = Layout.edge + 4
	-- Three heights, so that each curved edge is drawn by the upper part alone: this square grid lies lowest and runs
	-- in under the ring street, whose round outer edge covers its steps; the streets lie on it, under the ring street.
	k.cells(4, -656, -656, 328, 328, function(x, z)
		local far = math.sqrt(x * x + z * z)
		return far > 259 and far < edge and not inWell(holes, x, z) and "ground"
	end, function(_, x0, z0, x1, z1)
		k.box("ground", "ground", x0, 25.12, z0, x1, GROUND, z1, PAVE)
	end)

	for _, street in Layout.streets() do
		-- The ring street is the plaza team's.
		if street.own == "a" then
			continue
		end
		local n = math.ceil((street.a1 - street.a0) / 5)
		local step = (street.a1 - street.a0) / n
		local mid = (street.r0 + street.r1) / 2
		for i = 1, n do
			local a = street.a0 + (i - 0.5) * step
			local x = street.c[1] + mid * math.cos(math.rad(a))
			local z = street.c[2] + mid * math.sin(math.rad(a))
			local far = math.sqrt(x * x + z * z)
			-- A street that meets the ring street runs in under it.
			if far < 250 or far >= Layout.edge - 8 or inWell(holes, x, z) then
				continue
			end
			local put = Frame.put(k, Frame.at(street.c, a), "street")
			local w = Frame.chord(street.r1, step) / 2
			put(
				"street",
				-w,
				27.8,
				street.r0,
				w,
				ROAD,
				street.r1,
				STREET,
				{ material = "Concrete", shine = 0.04 }
			)
			-- One painted line each side, ending before the ring street.
			if far < 264 + w then
				continue
			end
			for _, at in { street.r0 + 2.5, street.r1 - 3.1 } do
				local half = Frame.chord(at, step) / 2
				put("paint", -half, ROAD, at, half, ROAD + 0.02, at + 0.6, PAINT, { solid = false })
			end
		end
	end

	for _, deck in Layout.decks() do
		local parts = Frame.deck(
			k,
			deck.c,
			deck.r0,
			deck.r1,
			deck.a0,
			deck.step,
			deck.n,
			deck.y0,
			deck.y1,
			"high road_greybox",
			DECK
		)
		for _, part in parts do
			for _, side in { -1, 1 } do
				local at = part.CFrame * CF.new(0, 3.2, side * (part.Size.Z / 2 - 0.6))
				k.part("high road_greybox", "parapet", { part.Size.X, 3.4, 1.2 }, at, TRIM)
			end
		end
		-- Each end stands on its own foot at the street's inner edge, with a head under the deck.
		local turn = Frame.chord((deck.r0 + deck.r1) / 2, deck.step)
		-- One foot stands at the outer edge, the other at the inner, clear of the pads on both sides of the avenue.
		local ends = { deck.a0 + 12 / turn * deck.step, deck.a0 + (deck.n - 12 / turn) * deck.step }
		for i, a in ends do
			local outer = deck.y0 > 80 and i == 1
			local za, zb = if outer then deck.r1 else deck.r0 - 7, if outer then deck.r1 + 7 else deck.r0
			local put = Frame.put(k, Frame.at(deck.c, a), "high road_greybox")
			-- Two slim posts and a head: one sees past them.
			for _, side in { -1, 1 } do
				put("foot", side * 5, 28, za + 1.5, side * 8, deck.y0 - 3, zb - 1.5, TRIM)
			end
			put("foot head", -12, deck.y0 - 3, za, 12, deck.y0, zb, DECK)
		end
	end

	for _, bridge in Layout.bridges() do
		local frame, from, to
		if bridge.from then
			local a, b = V.new(bridge.from[1], 0, bridge.from[2]), V.new(bridge.to[1], 0, bridge.to[2])
			frame, from, to = CF.lookAt(a, a - (b - a)), 0, (b - a).Magnitude
		else
			frame, from, to = Frame.at(bridge.c, bridge.a), bridge.r0, bridge.r1
		end
		local put = Frame.put(k, frame, "bridges")
		put("deck", -5, bridge.y - 2, from, 5, bridge.y, to, DECK)
		for _, side in { -1, 1 } do
			put("parapet", side * 3.8, bridge.y, from + 2, side * 5, bridge.y + 3.4, to - 2, TRIM)
			put("girder", side * 4, bridge.y - 3.2, from + 1, side * 5, bridge.y - 2, to - 1, TRIM)
		end
	end
end
