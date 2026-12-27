--!strict
-- Everything raised: viaduct, highway, walkway deck with its link and stairs, the high bridge and the crane.
local Kit = require("../../kit")
local Plan = require("../../plan")
local Shapes = require("./Shapes")
local Types = require("../../types")

type Kit = Kit.Kit

local detail, soft = Shapes.detail, Shapes.soft

-- Full relief between these z values; beyond them the fog eats it.
local FINE = { north = -170, south = 90 }
local TREAD = { rise = 0.5, run = 1 }
local CHECK = 0.5 -- size of one checker cell on the deck, in studs

-- Deck, across: open ladder frame, inner rail, walking lane.
local LANE = { x = Plan.deck.x + 4, w = Plan.deck.w - 4 }
-- Where stairs and link meet the deck: no rail, and a plate over the ladder frame.
local LANDING = { z1 = 36, z2 = 41 }
local DECK_LAMPS = { -62, -30, 2, 24, 62, 98 }
local LIT_LAMPS = { [-30] = true, [2] = true, [24] = true }

local function isFine(z: number): boolean
	return z > FINE.north and z < FINE.south
end

-- Slim post with a slanted stepped tube, leaning along z.
local function slantLamp(kit: Kit, x: number, y: number, z: number, high: number, mirror: boolean?)
	kit:box(x - 0.6, y, z - 0.6, 1.2, 1, 1.2, "steel")
	kit:box(x - 0.35, y + 1, z - 0.35, 0.7, high - 1, 0.7, "steel")
	kit:box(x - 0.45, y + high * 0.45, z - 0.45, 0.9, 0.4, 0.9, "trimLight", detail)
	for step = 0, 6 do
		local up, along = y + high - 0.6 + step * 0.25, z - 0.9 + step * 0.5
		kit:box(x - 0.4, up + 0.3, along, 0.8, 0.25, 0.5, "steel", soft)
		kit:glow(x - 0.25, up, along, 0.5, 0.3, 0.5, "white", { detail = true, mirror = mirror })
	end
end

local function viaduct(kit: Kit)
	kit:group("Viaduct")
	local v = Plan.viaduct
	local under = v.top - v.thick
	local long = v.z2 - v.z1
	kit:box(v.x + 1, under + 1, v.z1, v.w - 2, v.thick - 1, long, "trim")
	-- Box girders at both edges, and the lip the railing stands on.
	for _, x in { v.x, v.x + v.w - 1.5 } do
		kit:box(x, under, v.z1, 1.5, v.thick - 0.6, long, "wallSlate")
		kit:box(x - 0.25, v.top - 0.6, v.z1, 2, 0.6, long, "trimLight")
	end
	Shapes.rail(kit, "z", v.x, v.top, v.z1, long, 14)
	Shapes.rail(kit, "z", v.x + v.w - 0.8, v.top, v.z1, long, 14)
	-- Guide rails.
	for _, x in { v.x + 3.5, v.x + 7.5 } do
		kit:box(x, v.top, v.z1, 1, 0.5, long, "steel", detail)
	end
	kit:box(v.x + 5.5, under, v.z1, 1, 1, long, "steel", detail)
	kit:box(v.x + 8, under + 0.3, FINE.north, 0.5, 0.5, FINE.south - FINE.north, "steelRed", soft)

	local random = Kit.random(8)
	local z = FINE.north + 2
	local index = 0
	while z < FINE.south do
		index += 1
		kit:box(v.x + 1.5, under - 0.5, z, v.w - 3, 1.5, 1, "trim", soft)
		-- Fascia: raised panels of different length, some gaps, small blue lamps.
		local panel = 2 + math.floor(random() * 4)
		if random() > 0.25 then
			kit:box(v.x + v.w, under + 0.7, z, 0.4, 1.8, panel, "wallBlue", soft)
		end
		if random() > 0.45 then
			kit:glow(
				v.x + v.w - 1.2,
				under - 0.25,
				z + 2,
				0.9,
				0.25,
				0.8,
				"blue",
				{ detail = true, mirror = true }
			)
		end
		if random() > 0.7 then
			kit:glow(v.x + v.w + 0.4, under + 1.2, z + panel - 0.6, 0.2, 0.5, 0.6, "blue", { detail = true })
		end
		if index % 7 == 0 then
			-- Hanging lattice tray with cables.
			kit:box(v.x + 2, under - 3.4, z, 8, 0.3, 0.3, "steel", soft)
			kit:box(v.x + 2, under - 3.4, z, 0.3, 3.4, 0.3, "steel", soft)
			kit:box(v.x + 9.7, under - 3.4, z, 0.3, 3.4, 0.3, "steel", soft)
			kit:box(v.x + 2, under - 3.4, z + 9, 8, 0.3, 0.3, "steel", soft)
			kit:box(v.x + 2, under - 3.4, z + 9, 0.3, 3.4, 0.3, "steel", soft)
			kit:box(v.x + 9.7, under - 3.4, z + 9, 0.3, 3.4, 0.3, "steel", soft)
			for _, x in { 2, 4.6, 7.4, 9.7 } do
				kit:box(v.x + x, under - 3.1, z, 0.3, 0.3, 9.3, "steel", soft)
			end
		end
		z += 4 + index % 3
	end

	for post = v.z1 + 20, v.z2, 40 do
		local x, z0 = v.x + v.w / 2 - 2, post
		kit:box(x, 0, z0, 4, under, 4, "wallSlate")
		if not isFine(post) then
			continue
		end
		kit:box(x - 1, 0, z0 - 1, 6, 2.5, 6, "trim")
		kit:box(x - 0.5, 2.5, z0 - 0.5, 5, 1, 5, "wallSlate", detail)
		-- Stepped head.
		kit:box(x - 0.5, under - 6, z0 - 0.5, 5, 1.5, 5, "trim", detail)
		kit:box(x - 1.5, under - 4.5, z0 - 0.5, 7, 2, 5, "trim", detail)
		kit:box(x - 3, under - 2.5, z0 - 0.5, 10, 2.5, 5, "trim", detail)
		-- Two lit collars, a conduit and a control box.
		for _, y in { 15, 16.6 } do
			kit:glow(x - 0.25, y, z0 - 0.25, 4.5, 0.7, 4.5, "blue", { detail = true, mirror = true })
		end
		kit:box(x - 0.4, 14.2, z0 - 0.4, 4.8, 0.5, 4.8, "steel", detail)
		kit:box(x - 0.4, 17.8, z0 - 0.4, 4.8, 0.5, 4.8, "steel", detail)
		kit:box(x + 4, 3.5, z0 + 0.6, 0.6, under - 9.5, 0.6, "steelRed", soft)
		kit:box(x + 4, 3.5, z0 + 1.6, 0.4, under - 9.5, 0.4, "steel", soft)
		kit:box(x + 4, 5, z0 + 2.2, 1, 3, 1.6, "wallPale", detail)
		kit:glow(x + 5, 7, z0 + 2.6, 0.15, 0.3, 0.3, "red", { detail = true })
	end
end

local function highway(kit: Kit)
	kit:group("Highway")
	local h = Plan.highway
	local long = h.z2 - h.z1
	local under = h.top - h.thick
	kit:box(h.x + 1, under, h.z1, h.w - 2, h.thick, long, "groundDark", { material = "Asphalt" })
	for index, x in { h.x, h.x + h.w - 1 } do
		local out = if index == 1 then h.x - 0.5 else h.x + h.w
		-- Barrier in layers: foot, long light strip in pieces, pale cap, two rails.
		kit:box(x, under - 1, h.z1, 1, h.thick + 1, long, "wallSlate")
		kit:box(x, h.top, h.z1, 1, 2, long, "wallBlue")
		kit:box(out, under - 0.4, h.z1, 0.5, 0.8, long, "wallBlue", detail)
		kit:box(x, h.top + 2, h.z1, 1, 0.4, long, "wallSlate")
		kit:box(x + 0.3, h.top + 3.2, h.z1, 0.4, 0.3, long, "steel", detail)
		kit:box(x + 0.3, h.top + 4.4, h.z1, 0.4, 0.4, long, "wallSlate", detail)
		local random = Kit.random(30 + index)
		local z = h.z1
		while z < h.z2 do
			local piece = 7 + math.floor(random() * 9)
			if random() > 0.16 then
				kit:glow(
					out + (if index == 1 then 0.2 else 0),
					h.top - 0.3,
					z,
					0.3,
					0.7,
					math.min(piece, h.z2 - z),
					"lampSoft",
					{ detail = true }
				)
			end
			-- Second, thinner line under the cap: the streak of the traffic behind it.
			if random() > 0.4 then
				local long2 = math.min(piece * 1.6, h.z2 - z)
				kit:glow(
					out + (if index == 1 then 0.3 else 0),
					h.top + 1.75,
					z,
					0.2,
					0.25,
					long2 - 0.4,
					if random() > 0.35 then "white" else "teal",
					{ detail = true }
				)
			end
			kit:box(x + 0.25, h.top + 2.4, z, 0.5, 2.4, 0.6, "steel", detail)
			if isFine(z) then
				kit:box(out, h.top + 0.7, z + piece * 0.4, 0.5, 1, 2.4, "trim", soft)
				if random() > 0.5 then
					local dot = out + (if index == 1 then -0.15 else 0.5)
					kit:glow(dot, h.top + 1, z + piece * 0.4 + 0.8, 0.15, 0.4, 0.7, "red", { detail = true })
				end
			end
			z += piece + 1
		end
	end
	for z = h.z1 + 4, h.z2 - 8, 13 do
		kit:box(h.x + h.w / 2 - 0.25, h.top, z, 0.5, 0.16, 7, "paint", soft)
	end
	for _, x in { h.x + 2, h.x + h.w - 2.5 } do
		kit:box(x, h.top, h.z1, 0.4, 0.16, long, "paint", soft)
	end
	-- Cold light on the barrier, against the warm lamps of the plaza.
	for _, z in { 22, -14, -54 } do
		kit:light(h.x - 4, h.top - 1, z, "blue", 22, 1.1)
	end
	-- Slanted lamps on the far side, uneven. The deck stands behind them.
	for _, z in { -196, -150, -112, -71, -38, -4, 27, 66, 101 } do
		slantLamp(kit, h.x + h.w - 0.5, h.top + 2.4, z, 13)
	end
	for z = h.z1 + 20, h.z2, 40 do
		kit:box(h.x + 7, Plan.floor.lower, z, 6, under - Plan.floor.lower - 3, 5, "wallSlate")
		kit:box(h.x + 2, under - 3, z - 0.5, h.w - 4, 3, 6, "trim", detail)
		kit:box(h.x + 5, under - 5, z, 10, 2, 5, "trim", detail)
	end
end

local function checker(kit: Kit, x: number, z: number, w: number, d: number)
	local across, along = math.floor(w / CHECK), math.floor(d / CHECK)
	local panes: { Types.Pane } = {}
	for row = 0, along - 1 do
		for column = row % 2, across - 1, 2 do
			table.insert(panes, {
				u = column * CHECK,
				v = row * CHECK,
				w = CHECK,
				h = CHECK,
				colour = { 9, 9, 13 },
				alpha = 0.3,
			})
		end
	end
	kit:panel("+y", x, Plan.deck.top - 0.04, z, w, d, panes, { pixels = 16 })
end

local function deck(kit: Kit)
	kit:group("Deck")
	local d = Plan.deck
	local long = d.z2 - d.z1
	local under = d.top - d.thick
	-- Walking lane: plates with seams over two beams.
	local z, index = d.z1, 0
	while z < d.z2 do
		index += 1
		local piece = math.min(5 + index * 3 % 4, d.z2 - z)
		kit:box(
			LANE.x,
			d.top - 0.5,
			z + 0.05,
			LANE.w,
			0.5,
			piece - 0.1,
			Shapes.shade("trimLight", 0.55 + Shapes.hash(index, 0, 5) * 0.25)
		)
		if index % 3 ~= 0 then
			kit:box(LANE.x + 0.5, under - 0.6, z + 1, LANE.w - 1, 1, 0.8, "steel", soft)
		end
		z += piece
	end
	for near = -58, 48, 21 do
		checker(kit, LANE.x + 1, near, LANE.w - 2, 20)
	end
	kit:box(LANE.x, under, d.z1, 1, d.thick - 0.5, long, "wallSlate")
	kit:box(LANE.x + LANE.w - 1, under, d.z1, 1, d.thick - 0.5, long, "wallSlate")
	kit:box(LANE.x + 3.5, under + 0.3, d.z1, 1, d.thick - 0.8, long, "steel", detail)
	kit:box(LANE.x + 6, under - 0.8, d.z1, 0.6, 0.6, long, "steelRed", soft)

	-- Open ladder frame: you look through it into the canyon.
	kit:box(d.x, under, d.z1, 1, d.thick + 0.2, long, "wallSlate")
	for _, part in { { d.z1, LANDING.z1 }, { LANDING.z2, d.z2 } } do
		z = part[1]
		while z < part[2] - 2 do
			kit:box(d.x + 1, d.top - 1.2, z, LANE.x - d.x - 1, 1.2, 1, "trim")
			if Shapes.hash(z, 2, 0) > 0.72 then
				-- Some bays are closed with a grating or a junction box.
				kit:box(d.x + 1, d.top - 0.8, z + 1, LANE.x - d.x - 1, 0.4, 3, "steel")
			end
			z += 6
		end
		Shapes.rail(kit, "z", LANE.x, d.top, part[1], part[2] - part[1], 6, true)
	end
	kit:box(
		d.x + 1,
		d.top - 0.5,
		LANDING.z1,
		LANE.x - d.x - 1,
		0.5,
		LANDING.z2 - LANDING.z1,
		Shapes.shade("trimLight", 1.1)
	)
	for _, side in { LANDING.z1 - 0.8, LANDING.z2 } do
		Shapes.rail(kit, "x", d.x, d.top, side, LANE.x - d.x, 4)
	end
	-- Outer railing, open at the link.
	local link = Plan.deckLink
	local east = d.x + d.w - 0.8
	Shapes.rail(kit, "z", east, d.top, d.z1, link.z1 - d.z1, 7, true)
	Shapes.rail(kit, "z", east, d.top, link.z2, d.z2 - link.z2, 7, true)
	Shapes.rail(kit, "x", LANE.x, d.top, d.z1, LANE.w, 4)
	Shapes.rail(kit, "x", LANE.x, d.top, d.z2 - 0.8, LANE.w, 4)

	for _, at in DECK_LAMPS do
		slantLamp(kit, LANE.x - 0.5, d.top, at, 13)
		if LIT_LAMPS[at] then
			kit:light(LANE.x + 1.2, d.top + 12, at, "white", 30, 0.6, { shadows = at == 2 })
		end
	end

	-- Trestles: two legs, cross beams, stepped bracing in the upper part.
	for post = d.z1 + 14, d.z2, 40 do
		for _, x in { d.x + 0.5, d.x + d.w - 3 } do
			kit:box(x, Plan.floor.lower, post, 2.5, under - Plan.floor.lower, 2.5, "wallSlate")
			kit:glow(x - 0.15, 21, post - 0.15, 2.8, 0.5, 2.8, "ember", { detail = true })
		end
		for _, y in { 30, 8, -14, -36 } do
			kit:box(d.x, y, post + 0.25, d.w, 2, 2, "steel", detail)
		end
		Shapes.diagonal(kit, "x", post + 0.75, d.x + 3, 10, d.x + d.w - 3, 30, 0.8, 9, "steel")
		Shapes.diagonal(kit, "x", post + 1.75, d.x + 3, 30, d.x + d.w - 3, 10, 0.8, 9, "steel")
	end
	-- Hanging cables and work lamps below.
	for step, at in { -52, -21, 15, 49 } do
		kit:cable(
			{ d.x + 1, under - 0.5, at },
			{ LANE.x + 6, under - 0.5, at + 17 },
			3 + step % 2 * 2,
			0.35,
			"black"
		)
		kit:glow(LANE.x + 2, under - 1, at + 6, 4, 0.4, 0.7, "lampSoft", { detail = true })
	end

	-- Machine cabin hanging off the rail.
	kit:group("DeckCabin")
	local x, y, zc = d.x + d.w + 0.4, 27, 12
	kit:box(x, y, zc, 10, 11, 15, "wallSlate")
	kit:box(x + 0.6, y + 11, zc + 0.6, 8.8, 0.8, 13.8, "trim")
	kit:box(x + 1.5, y + 11.8, zc + 2, 4, 1.4, 5, "trimLight", detail)
	for bar = 0, 4 do
		kit:box(x + 1.8, y + 13.2, zc + 2.4 + bar * 0.9, 3.4, 0.25, 0.45, "steel", soft)
	end
	kit:box(x + 7, y + 11.8, zc + 9, 1.4, 4, 1.4, "steel", detail)
	kit:box(x + 6.6, y + 15.8, zc + 8.6, 2.2, 0.6, 2.2, "trimLight", detail)
	for rib = 0, 6 do
		kit:box(x + 0.4 + rib * 1.4, y + 0.5, zc + 15, 0.6, 9.8, 0.5, "trim", soft)
	end
	kit:box(x - 0.2, y + 8.6, zc - 0.3, 10.6, 0.6, 15.9, "trimLight", detail)
	kit:panel("+z", x + 0.4, y + 1, zc + 15.4, 9, 9.5, {
		{ u = 1, v = 6.8, w = 0.8, h = 0.9, colour = { 255, 118, 48 } },
		{ u = 2.4, v = 6.8, w = 0.8, h = 0.9, colour = { 255, 118, 48 } },
		{ u = 3.8, v = 6.8, w = 0.8, h = 0.9, colour = { 253, 181, 61 } },
		{ u = 6.9, v = 6.3, w = 1.2, h = 1.4, colour = { 255, 118, 48 } },
		{ u = 1.2, v = 5.4, w = 7, h = 0.25, colour = { 255, 98, 40 } },
	})
	kit:box(x + 2, y - 2, zc + 2, 1, 2, 11, "steel", detail)
	kit:box(x + 7, y - 2, zc + 2, 1, 2, 11, "steel", detail)
	Shapes.diagonal(kit, "x", zc + 4, x, y - 8, x + 9, y - 0.5, 0.9, 9, "steel")
	Shapes.diagonal(kit, "x", zc + 11, x, y - 8, x + 9, y - 0.5, 0.9, 9, "steel")
end

local function link(kit: Kit)
	kit:group("DeckLink")
	local l = Plan.deckLink
	for x = l.x, l.x + l.w - 1, 6 do
		kit:box(
			x + 0.05,
			l.top - 0.5,
			l.z1,
			5.9,
			0.5,
			l.z2 - l.z1,
			Shapes.shade("trimLight", 0.7 + Shapes.hash(x, 0, 0) * 0.3)
		)
		kit:box(x + 2, l.top - 1.6, l.z1 + 1, 0.8, 1.1, l.z2 - l.z1 - 2, "steel", soft)
	end
	checker(kit, l.x + 2, l.z1 + 1.5, 20, 9)
	for _, z in { l.z1, l.z2 - 1 } do
		kit:box(l.x, l.top - l.thick - 1, z, l.w, l.thick + 0.5, 1, "wallSlate")
	end
	Shapes.rail(kit, "x", l.x, l.top, l.z1, l.w, 6, true)
	Shapes.rail(kit, "x", l.x, l.top, l.z2 - 0.8, l.w, 6, true)
	-- Lit porch where the link meets the building.
	local x = l.x + l.w
	local wide = l.z2 - l.z1
	for _, z in { l.z1, l.z2 - 1.5 } do
		kit:box(x - 8, l.top, z, 1.5, 10, 1.5, "wallSlate")
		kit:box(x - 1.5, l.top, z, 1.5, 10, 1.5, "wallSlate")
	end
	kit:box(x - 9, l.top + 10, l.z1 - 1, 9, 1, wide + 2, "trim")
	kit:box(x - 9.5, l.top + 10.4, l.z1 - 1.5, 0.5, 1.4, wide + 3, "trimLight", detail)
	kit:glow(x - 9.3, l.top + 9.7, l.z1, 0.4, 0.3, wide, "orange", { detail = true })
	kit:glow(x - 6, l.top + 9.7, l.z1 + 3, 3, 0.3, wide - 6, "lampSoft", { detail = true })
	kit:light(x - 5, l.top + 8, (l.z1 + l.z2) / 2, "lamp", 26, 1.1)
end

local function stairs(kit: Kit)
	kit:group("DeckStairs")
	local x, top = 22, Plan.deck.top
	local wide, south, north = 4.5, 59, 41
	local lanes = { x, x + 5.5 }
	local steps = (south - north) / TREAD.run
	local flight = steps * TREAD.rise
	for turn = 0, 3 do
		local lane, y = lanes[turn % 2 + 1], turn * flight
		local down = turn % 2 == 1
		for step = 0, steps - 1 do
			local z = if down then south - (step + 1) * TREAD.run else north + step * TREAD.run
			kit:box(
				lane,
				y + step * TREAD.rise - 0.5,
				z,
				wide,
				1,
				TREAD.run,
				Shapes.shade("trimLight", if step % 2 == 0 then 1.05 else 0.9)
			)
		end
		-- Stringers with a stepped hand rail.
		for _, side in { lane - 0.4, lane + wide } do
			for step = 0, steps - 1, 3 do
				local z = if down then south - (step + 3) * TREAD.run else north + step * TREAD.run
				local at = y + (step + 1) * TREAD.rise
				kit:box(side, at - 1.6, z, 0.4, 1.9, 3 * TREAD.run, "steelRed", detail)
				kit:box(side, at + 3.2, z, 0.4, 0.5, 3 * TREAD.run, "trimLight")
				kit:box(side, at + 0.3, z + 1.2, 0.4, 2.9, 0.4, "steel", soft)
			end
		end
	end
	local across = 10
	for index, y in { flight, flight * 3 } do
		kit:box(x, y - 0.8, south, across, 0.8, 5, "trimLight")
		Shapes.rail(kit, "x", x, y, south + 4.2, across, 5)
		Shapes.rail(kit, "z", x - 0.6, y, south, 5, 5)
		Shapes.rail(kit, "z", x + across - 0.2, y, south, 5, 5)
		kit:glow(x + 4, y - 1.1, south + 1, 2, 0.3, 3, "lampSoft", { detail = true })
		if index == 1 then
			kit:light(x + 5, y - 2, south + 2, "lamp", 22, 0.9)
		end
	end
	kit:box(x, flight * 2 - 0.8, LANDING.z1, across, 0.8, 5, "trimLight")
	Shapes.rail(kit, "x", x, flight * 2, LANDING.z1 - 0.6, across, 5)
	Shapes.rail(kit, "z", x - 0.6, flight * 2, LANDING.z1, 5, 5)
	Shapes.rail(kit, "z", x + across - 0.2, flight * 2, LANDING.z1, 5, 5)
	-- Frame.
	for _, post in
		{ { x - 1.4, 40 }, { x + across, 35 }, { x - 1.4, 58 }, { x + across + 0.4, 58 }, { x + 4.55, 64 } }
	do
		kit:box(post[1], 0, post[2], 0.9, top + 9, 0.9, "steel")
	end
	-- Footbridge from the top landing to the deck.
	local far = Plan.deck.x
	for px = x, far - 1, 6 do
		kit:box(
			px + 0.05,
			top - 0.5,
			LANDING.z1,
			math.min(6, far - px) - 0.1,
			0.5,
			5,
			Shapes.shade("trimLight", 0.95 + Shapes.hash(px, 1, 1) * 0.35)
		)
	end
	for _, z in { LANDING.z1 - 0.6, LANDING.z2 - 0.2 } do
		local from = if z < LANDING.z1 then x else x + across
		kit:box(from, top - 3, z, far - from, 2.4, 0.8, "wallSlate")
		Shapes.rail(kit, "x", from, top, z, far - from, 7)
		local a, up = from + 1, true
		while a + 5 < far do
			Shapes.diagonal(
				kit,
				"x",
				z + 0.1,
				a,
				if up then top - 8 else top - 3,
				a + 5,
				if up then top - 3 else top - 8,
				0.6,
				5,
				"steel"
			)
			a += 5
			up = not up
		end
		kit:box(from, top - 8.6, z, far - from, 0.7, 0.7, "steel", detail)
	end
	Shapes.rail(kit, "z", x - 0.6, top, LANDING.z1, 5, 5)
	Shapes.rail(kit, "x", x, top, LANDING.z2 - 0.2, 5.5, 6)
	-- Open portal frames over the footbridge, some of them lit.
	for index, px in { x + across + 1, x + across + 10, x + across + 17, x + across + 28, x + across + 36 } do
		kit:box(px, top, LANDING.z1 - 0.5, 0.7, 8.5, 0.6, "steel", detail)
		kit:box(px, top, LANDING.z2 - 0.1, 0.7, 8.5, 0.6, "steel", detail)
		kit:box(px - 0.2, top + 8.5, LANDING.z1 - 1, 1.1, 0.6, 7, "wallSlate", detail)
		if index % 2 == 1 then
			kit:glow(px + 0.1, top + 8.2, LANDING.z1 + 1, 0.5, 0.3, 3, "lampSoft", { detail = true })
		end
	end
end

local function bridge(kit: Kit)
	kit:group("Bridge")
	local b = Plan.bridge
	local long = b.x2 - b.x1
	local under = b.top - b.thick
	kit:box(b.x1, b.top - 0.8, b.z, long, 0.8, b.d, "trimLight")
	for _, z in { b.z, b.z + b.d - 1 } do
		kit:box(b.x1, under, z, long, b.thick - 0.8, 1, "wallSlate")
		kit:box(b.x1, under - 6, z, long, 1, 1, "steel", detail)
		local x, up = b.x1, true
		while x + 7 <= b.x2 do
			Shapes.diagonal(
				kit,
				"x",
				z + 0.2,
				x,
				if up then under - 5 else under,
				x + 7,
				if up then under else under - 5,
				0.7,
				5,
				"steel"
			)
			kit:box(x, under - 5, z + 0.1, 0.7, 5, 0.8, "steel", soft)
			x += 7
			up = not up
		end
	end
	Shapes.rail(kit, "x", b.x1, b.top, b.z, long, 9)
	Shapes.rail(kit, "x", b.x1, b.top, b.z + b.d - 0.8, long, 9)
	for index = 0, 21 do
		local x = b.x1 + 3 + index * 10
		kit:box(x, under - 0.4, b.z + 1, 1.2, 1.2, b.d - 2, "steel", soft)
		if index % 5 ~= 2 then
			kit:glow(x + 2.5, b.top - 1.2, b.z + b.d, 4.5, 0.4, 0.3, "white", { detail = true })
		end
	end
	for _, x in { -52, -21, 17, 46, 83, 118 } do
		slantLamp(kit, x, b.top, b.z + b.d - 1.5, 12)
	end
	for _, x in { -30, 36, 92 } do
		local foot = if x < 0 then 0 else Plan.floor.lower
		kit:box(x, foot, b.z + 2, 4, under - 6 - foot, 4, "wallSlate")
		kit:box(x - 2, under - 9, b.z + 1, 8, 3, 6, "trim", detail)
	end
end

local function crane(kit: Kit)
	kit:group("Crane")
	local c = Plan.crane
	local size, module = 6, 7
	for _, corner in { { 0, 0 }, { size - 1, 0 }, { 0, size - 1 }, { size - 1, size - 1 } } do
		kit:box(c.x + corner[1], c.base, c.z + corner[2], 1, c.top - c.base, 1, "steelRed")
	end
	local y, up = -20, true
	while y < c.top - module do
		kit:box(c.x, y, c.z, size, 0.7, size, "steelRed", soft)
		if y > -10 then
			for _, z in { c.z + 0.2, c.z + size - 0.8 } do
				local from, to = c.x + 1, c.x + size - 1
				Shapes.diagonal(
					kit,
					"x",
					z,
					if up then from else to,
					y + 0.7,
					if up then to else from,
					y + module,
					0.6,
					5,
					"steelRed"
				)
			end
			Shapes.diagonal(
				kit,
				"z",
				c.x + 0.2,
				if up then c.z + 1 else c.z + size - 1,
				y + 0.7,
				if up then c.z + size - 1 else c.z + 1,
				y + module,
				0.6,
				5,
				"steelRed"
			)
		end
		y += module
		up = not up
	end
	-- Slewing ring, cab, jib as two chords with stepped bars, counterweights, mast head and stays.
	kit:box(c.x - 1, c.top - 2, c.z - 1, 8, 2, 8, "steel")
	kit:box(c.x - 5, c.top - 6, c.z + 1, 4, 5, 5, "wallRust")
	kit:panel("+z", c.x - 5, c.top - 6, c.z + 6, 4, 5, {
		{ u = 0.5, v = 1.6, w = 1.3, h = 2.4, colour = { 255, 118, 48 } },
		{ u = 2.2, v = 1.6, w = 1.3, h = 2.4, colour = { 255, 150, 60 } },
	})
	local west, east = c.x - 40, c.x + 26
	for _, z in { c.z + 1, c.z + 4.2 } do
		kit:box(west, c.top, z, east - west, 0.8, 0.8, "steelRed")
	end
	kit:box(west + 3, c.top + 4, c.z + 2.6, east - west - 16, 0.8, 0.8, "steelRed", detail)
	local x = west + 3
	up = true
	while x + 4 < east - 13 do
		Shapes.diagonal(
			kit,
			"x",
			c.z + 2.7,
			x,
			if up then c.top + 0.8 else c.top + 4,
			x + 4,
			if up then c.top + 4 else c.top + 0.8,
			0.6,
			4,
			"steelRed"
		)
		kit:box(x, c.top, c.z + 1.8, 0.6, 0.6, 2.4, "steelRed", soft)
		x += 4
		up = not up
	end
	kit:box(east - 11, c.top - 4, c.z + 0.5, 4, 6, 5, "wallSlate")
	kit:box(east - 6, c.top - 5, c.z + 0.5, 5, 7, 5, "wallGrey")
	kit:box(c.x + 1, c.top, c.z + 1.5, 1, 15, 1, "steelRed")
	kit:box(c.x + 4, c.top, c.z + 3.5, 1, 15, 1, "steelRed")
	kit:box(c.x + 0.5, c.top + 15, c.z + 1, 5, 1.5, 4, "steel")
	kit:glow(c.x + 2.5, c.top + 16.5, c.z + 2.5, 1, 1, 1, "red", { detail = true })
	Shapes.diagonal(kit, "x", c.z + 2.7, c.x + 1, c.top + 15, west + 14, c.top + 4.5, 0.6, 20, "steel")
	Shapes.diagonal(kit, "x", c.z + 2.7, c.x + 5, c.top + 15, east - 7, c.top + 2, 0.6, 12, "steel")
	-- Trolley, chain and a hanging container.
	local hook = west + 17
	kit:box(hook - 1.5, c.top - 1.2, c.z + 0.8, 3, 1.2, 4.4, "steel", detail)
	for ring = 0, 13 do
		local flat = ring % 2 == 0
		kit:box(
			hook - (if flat then 0.45 else 0.2),
			c.top - 2.2 - ring,
			c.z + 3 - (if flat then 0.2 else 0.45),
			if flat then 0.9 else 0.4,
			1.1,
			if flat then 0.4 else 0.9,
			"steel",
			soft
		)
	end
	local y0 = c.top - 22
	kit:box(hook - 5, y0, c.z, 10, 5.5, 6, "wallRust", detail)
	for rib = 0, 7 do
		kit:box(hook - 4.7 + rib * 1.25, y0 + 0.5, c.z + 6, 0.6, 4.5, 0.3, "steelRed", soft)
	end
	kit:box(hook - 5.2, y0 + 5.1, c.z - 0.2, 10.4, 0.6, 6.4, "trimLight", soft)
	Shapes.diagonal(kit, "x", c.z + 2.8, hook - 4.5, y0 + 5.5, hook, y0 + 8, 0.4, 5, "steel")
	Shapes.diagonal(kit, "x", c.z + 2.8, hook, y0 + 8, hook + 4.5, y0 + 5.5, 0.4, 5, "steel")
end

return function(kit: Kit)
	viaduct(kit)
	highway(kit)
	deck(kit)
	link(kit)
	stairs(kit)
	bridge(kit)
	crane(kit)
end
