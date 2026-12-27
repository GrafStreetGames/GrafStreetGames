--!strict
-- Everything raised: viaduct, highway, walkway deck with its link and stairs, the high bridge and the water tower.
local Kit = require("../../kit")
local Plan = require("../../plan")
local Rails = require("../../rails")
local Shapes = require("./Shapes")
local Types = require("../../types")

type Kit = Kit.Kit

local detail, soft = Shapes.detail, Shapes.soft

-- Full relief between these z values; beyond them the fog eats it.
local FINE = { north = -170, south = 90 }
local RAIL = Rails.edge -- from an edge to the middle of the rail on it
local TREAD_PLATE = { pitch = 1.25, row = 0.5, bar = 0.8 } -- pattern of the deck plates, in studs

-- Deck, across: open ladder frame, inner rail, walking lane.
local LANE = { x = Plan.deck.x + 4, w = Plan.deck.w - 4 }
-- Where stairs and link meet the deck: no rail, and a plate over the ladder frame.
local LANDING = { z1 = 36, z2 = 41 }
-- The stairs from the plaza: lower edge of the first flight, and the width of a flight.
local STAIR = { side = 19, wide = 4.5 }
local PORCH = 4.5 -- the rails of the link end this far from the building, at the gallery of the shops
local DECK_LAMPS = { -62, -30, 2, 24, 62, 98 }
local LIT_LAMPS = { [-30] = true, [2] = true, [24] = true }

local function isFine(z: number): boolean
	return z > FINE.north and z < FINE.south
end

-- Slim post with a flat hood that hangs over the walkway. Only a thin line of light shows below it.
local function hoodLamp(kit: Kit, x: number, y: number, z: number, high: number)
	kit:box(x - 0.6, y, z - 0.6, 1.2, 1, 1.2, "steel")
	kit:box(x - 0.3, y + 1, z - 0.3, 0.6, high - 1, 0.6, "steel")
	kit:box(x - 0.45, y + high * 0.45, z - 0.45, 0.9, 0.4, 0.9, "trimLight", detail)
	kit:box(x - 0.2, y + high, z - 2.4, 0.4, 0.4, 3, "steel", detail)
	kit:box(x - 0.6, y + high - 0.1, z - 4.8, 1.2, 0.35, 2.8, "trimLight", detail)
	kit:glow(x - 0.35, y + high - 0.3, z - 4.5, 0.7, 0.2, 2.2, "lampSoft", { detail = true })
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
	for _, x in { v.x + RAIL, v.x + v.w - RAIL } do
		Rails.run(kit, { { x, v.top, v.z1 + RAIL }, { x, v.top, v.z2 - RAIL } }, { gap = 14 })
	end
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
		-- Fascia: raised panels of different length, some gaps, small dim lamps.
		local panel = 2 + math.floor(random() * 4)
		local fascia = random() > 0.25
		if fascia then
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
				"ember",
				{ detail = true, mirror = true }
			)
		end
		if fascia and random() > 0.7 then
			kit:glow(v.x + v.w + 0.4, under + 1.2, z + panel - 0.6, 0.2, 0.5, 0.6, "ember", { detail = true })
		end
		if index % 7 == 0 then
			-- Hanging lattice tray with cables.
			kit:box(v.x + 2, under - 3.4, z, 8, 0.3, 0.3, "steel", soft)
			kit:box(v.x + 2, under - 3.4, z, 0.3, 4.5, 0.3, "steel", soft)
			kit:box(v.x + 9.7, under - 3.4, z, 0.3, 4.5, 0.3, "steel", soft)
			kit:box(v.x + 2, under - 3.4, z + 9, 8, 0.3, 0.3, "steel", soft)
			kit:box(v.x + 2, under - 3.4, z + 9, 0.3, 4.5, 0.3, "steel", soft)
			kit:box(v.x + 9.7, under - 3.4, z + 9, 0.3, 4.5, 0.3, "steel", soft)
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
		-- A pair of upright light bars, a conduit and a control box.
		for _, side in { x - 0.2, x + 3.7 } do
			kit:glow(side, 9, z0 + 4, 0.5, 9.5, 0.25, "amber", { detail = true })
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
	-- Hood lamps on the far side, uneven. The deck stands behind them.
	for _, z in { -196, -150, -112, -71, -38, -4, 27, 66, 101 } do
		hoodLamp(kit, h.x + h.w - 0.5, h.top + 2.4, z, 13)
	end
	for z = h.z1 + 20, h.z2, 40 do
		kit:box(h.x + 7, Plan.floor.lower, z, 6, under - Plan.floor.lower - 3, 5, "wallSlate")
		kit:box(h.x + 2, under - 3, z - 0.5, h.w - 4, 3, 6, "trim", detail)
		kit:box(h.x + 5, under - 5, z, 10, 2, 5, "trim", detail)
	end
end

-- Tread plate: short raised bars in shifted rows, worn away in places.
local function tread(kit: Kit, x: number, z: number, w: number, d: number)
	local panes: { Types.Pane } = {}
	for row = 0, math.floor(d / TREAD_PLATE.row) - 1 do
		for column = 0, math.floor(w / TREAD_PLATE.pitch) - 1 do
			local u = column * TREAD_PLATE.pitch + row % 2 * TREAD_PLATE.pitch / 2
			local worn = Shapes.hash(column + math.floor(x), row // 3, math.floor(z))
			if u + TREAD_PLATE.bar < w and worn > 0.12 then
				table.insert(panes, {
					u = u,
					v = row * TREAD_PLATE.row,
					w = TREAD_PLATE.bar,
					h = 0.16,
					colour = { 9, 9, 13 },
					alpha = 0.35 + worn * 0.3,
				})
			end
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
			Shapes.shade("trimLight", 0.62 + Shapes.hash(index, 0, 5) * 0.2),
			{ material = "Marble" }
		)
		if index % 3 ~= 0 then
			kit:box(LANE.x + 0.5, under - 0.6, z + 1, LANE.w - 1, 1, 0.8, "steel", soft)
		end
		z += piece
	end
	for near = -58, 48, 21 do
		tread(kit, LANE.x + 1, near, LANE.w - 2, 20)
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
	-- Outer railing: round both ends of the deck and out along the link. The inner one belongs to the stairs.
	local link = Plan.deckLink
	local lane, east = LANE.x + RAIL, d.x + d.w - RAIL
	local porch = link.x + link.w - PORCH
	for _, part in { { d.z1 + RAIL, link.z1 + RAIL }, { d.z2 - RAIL, link.z2 - RAIL } } do
		Rails.run(kit, {
			{ lane, d.top, part[1] },
			{ east, d.top, part[1] },
			{ east, d.top, part[2] },
			{ porch, d.top, part[2] },
		}, { gap = 6, from = "joined" })
	end

	for _, at in DECK_LAMPS do
		hoodLamp(kit, LANE.x - 0.5, d.top, at, 13)
		if LIT_LAMPS[at] then
			kit:light(LANE.x + 0.5, d.top + 11.5, at - 3.4, "lamp", 30, 0.8, { shadows = at == 2 })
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
		Shapes.diagonal(kit, "x", post + 0.75, d.x + 3, 10, d.x + d.w - 3, 30, 0.8, "steel")
		Shapes.diagonal(kit, "x", post + 1.75, d.x + 3, 30, d.x + d.w - 3, 10, 0.8, "steel")
	end
	-- Hanging cables and work lamps below.
	for step, at in { -52, -21, 15, 49 } do
		Rails.cable(
			kit,
			{ d.x + 0.5, under + 0.2, at },
			{ LANE.x + 6.3, under - 0.4, at + 17 },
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
	-- Two arms from the deck girder hold it.
	for _, arm in { zc + 2, zc + 12 } do
		kit:box(d.x + d.w - 1, d.top - 1.8, arm, 2.2, 1.2, 1, "steel", detail)
	end
	kit:box(x + 0.6, y + 11, zc + 0.6, 8.8, 0.8, 13.8, "wallGrey")
	-- Roof sheets with seams, patches and a drain.
	kit:panel("+y", x + 0.6, y + 11.84, zc + 0.6, 8.8, 13.8, {
		{ u = 0, v = 3.4, w = 8.8, h = 0.2, colour = { 14, 14, 20 }, alpha = 0.3 },
		{ u = 0, v = 7, w = 8.8, h = 0.2, colour = { 14, 14, 20 }, alpha = 0.3 },
		{ u = 0, v = 10.6, w = 8.8, h = 0.2, colour = { 14, 14, 20 }, alpha = 0.3 },
		{ u = 4.3, v = 0, w = 0.2, h = 13.8, colour = { 14, 14, 20 }, alpha = 0.4 },
		{ u = 5.2, v = 3.8, w = 2.6, h = 2.8, colour = { 96, 100, 122 }, alpha = 0.6 },
		{ u = 0.6, v = 11.2, w = 3, h = 1.8, colour = { 88, 60, 52 }, alpha = 0.5 },
		{ u = 7.4, v = 0.8, w = 0.8, h = 0.8, colour = { 6, 6, 9 }, alpha = 0.1 },
	}, { pixels = 16 })
	kit:glow(x + 1.5, y + 12.1, zc + 7, 0.8, 0.5, 0.15, "amber", { detail = true })
	kit:glow(x + 3.1, y + 12.1, zc + 7, 0.4, 0.5, 0.15, "red", { detail = true })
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
	-- Braces from a beam on the leg of the trestle.
	kit:box(x - 1, y - 8.6, zc + 3.5, 1.4, 1.2, 11.5, "steel", detail)
	Shapes.diagonal(kit, "x", zc + 4, x, y - 8, x + 9, y - 0.2, 0.9, "steel")
	Shapes.diagonal(kit, "x", zc + 11, x, y - 8, x + 9, y - 0.2, 0.9, "steel")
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
	tread(kit, l.x + 2, l.z1 + 1.5, 20, 9)
	for _, z in { l.z1, l.z2 - 1 } do
		kit:box(l.x, l.top - l.thick - 1, z, l.w, l.thick + 0.5, 1, "wallSlate")
	end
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
	local s, top, x = STAIR, Plan.deck.top, Plan.deck.x
	local west = s.side - 0.2
	local lane = LANE.x + RAIL
	-- The outer rail runs from the plaza up all four flights, over the footbridge and on along the deck to its south end.
	local middle = Rails.tower(kit, {
		axis = "z",
		side = s.side,
		start = LANDING.z2,
		base = 0,
		flights = 4,
		rise = top / 4,
		wide = s.wide,
		deep = LANDING.z2 - LANDING.z1,
		exit = { { lane, top, LANDING.z2 }, { lane, top, Plan.deck.z2 - RAIL } },
	})
	-- Round the back of the top landing: from the middle post to the footbridge.
	Rails.run(kit, {
		middle,
		{ west, top, LANDING.z2 },
		{ west, top, LANDING.z1 + RAIL },
		{ lane, top, LANDING.z1 + RAIL },
		{ lane, top, Plan.deck.z1 + RAIL },
	}, { from = "joined" })
	for _, turn in { 1, 3 } do
		local y = turn * top / 4
		kit:glow(s.side + 3, y - 1.1, LANDING.z2 + 19, 4, 0.3, 1.1, "lampSoft", { detail = true })
		if turn == 1 then
			kit:light(s.side + 5, y - 2, LANDING.z2 + 20, "lamp", 22, 0.9)
		end
	end
	-- Footbridge from the top landing to the deck: plates on two girders with a lattice below.
	local from = s.side + s.wide * 2 + 1.55
	for px = from, x - 1, 6 do
		kit:box(
			px + 0.05,
			top - 0.5,
			LANDING.z1,
			math.min(6, x - px) - 0.1,
			0.5,
			LANDING.z2 - LANDING.z1 + RAIL,
			Shapes.shade("trimLight", 0.95 + Shapes.hash(px, 1, 1) * 0.35)
		)
	end
	for _, z in { LANDING.z1, LANDING.z2 - 0.45 } do
		kit:box(from, top - 3, z, x - from, 2.5, 0.8, "wallSlate")
		local a, up = from + 1, true
		while a + 5 < x do
			Shapes.diagonal(
				kit,
				"x",
				z + 0.1,
				a,
				if up then top - 8 else top - 3,
				a + 5,
				if up then top - 3 else top - 8,
				0.6,
				"steel"
			)
			a += 5
			up = not up
		end
		kit:box(from, top - 8.6, z, x - from, 0.7, 0.7, "steel", detail)
		for _, last in { from, x - 0.7 } do
			kit:box(last, top - 7.9, z + 0.05, 0.7, 5, 0.6, "steel", soft)
		end
	end
	-- Open portal frames over the footbridge, some of them lit. They stand on the outside of the girders.
	for index, px in { from + 1, from + 10, from + 17, from + 28, from + 36 } do
		kit:box(px, top - 1.5, LANDING.z1 - 0.6, 0.7, 10, 0.6, "steel", detail)
		kit:box(px, top - 1.5, LANDING.z2 + 0.35, 0.7, 10, 0.6, "steel", detail)
		kit:box(px - 0.2, top + 8.5, LANDING.z1 - 1, 1.1, 0.6, 7.4, "wallSlate", detail)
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
				"steel"
			)
			kit:box(x, under - 5, z + 0.1, 0.7, 5, 0.8, "steel", soft)
			x += 7
			up = not up
		end
		kit:box(b.x2 - 0.7, under - 5, z + 0.1, 0.7, 5, 0.8, "steel", soft)
	end
	for _, z in { b.z + RAIL, b.z + b.d - RAIL } do
		Rails.run(kit, { { b.x1 + RAIL, b.top, z }, { b.x2 - RAIL, b.top, z } }, { gap = 9 })
	end
	for index = 0, 21 do
		local x = b.x1 + 3 + index * 10
		kit:box(x, under - 0.4, b.z + 1, 1.2, 1.2, b.d - 2, "steel", soft)
		if index % 5 ~= 2 then
			kit:glow(x + 2.5, b.top - 1.2, b.z + b.d, 4.5, 0.4, 0.3, "white", { detail = true })
		end
	end
	for _, x in { -52, -21, 17, 46, 83, 118 } do
		hoodLamp(kit, x, b.top, b.z + b.d - 1.5, 12)
	end
	for _, x in { -30, 36, 92 } do
		local foot = if x < 0 then 0 else Plan.floor.lower
		kit:box(x, foot, b.z + 2, 4, under - 6 - foot, 4, "wallSlate")
		kit:box(x - 2, under - 9, b.z + 1, 8, 3, 6, "trim", detail)
	end
end

-- Water tower on four braced legs, with a gallery and a stepped cap.
local function tank(kit: Kit)
	kit:group("WaterTower")
	local t = Plan.tank
	local r = t.radius
	local function ring(y: number, radius: number, high: number, colour: any)
		-- Three boxes make a stepped round.
		local a, b = radius * 0.42, radius * 0.75
		kit:box(t.x - radius, y, t.z - a, radius * 2, high, a * 2, colour)
		kit:box(t.x - b, y, t.z - b, b * 2, high, b * 2, colour)
		kit:box(t.x - a, y, t.z - radius, a * 2, high, radius * 2, colour)
	end
	local reach = 4.2
	for _, leg in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		kit:box(
			t.x + leg[1] * reach - 0.6,
			t.base,
			t.z + leg[2] * reach - 0.6,
			1.2,
			t.low - t.base,
			1.2,
			"steelRed"
		)
	end
	for y = -30, t.low - 14, 14 do
		for _, side in { -1, 1 } do
			kit:box(t.x - reach, y, t.z + side * reach - 0.3, reach * 2, 0.7, 0.6, "steel", detail)
			kit:box(t.x + side * reach - 0.3, y, t.z - reach, 0.6, 0.7, reach * 2, "steel", detail)
			local z = t.z + side * reach - 0.2
			Shapes.diagonal(kit, "x", z, t.x - reach, y + 0.7, t.x + reach, y + 14, 0.4, "steel")
			Shapes.diagonal(kit, "x", z, t.x + reach, y + 0.7, t.x - reach, y + 14, 0.4, "steel")
		end
	end
	ring(t.low - 1, r + 1.6, 0.7, "steel")
	ring(t.low - 0.3, r, t.high - t.low, "wallRust")
	for index, y in { t.low + 2.5, t.low + 7, t.low + 11.5 } do
		ring(y, r + 0.25, 0.5, if index == 2 then "trimLight" else "steelRed")
	end
	ring(t.high - 0.3, r + 0.8, 0.9, "trimLight")
	ring(t.high + 0.6, r - 2, 1.6, "wallRust")
	ring(t.high + 2.2, r - 4.4, 1.6, "steelRed")
	kit:box(t.x - 0.3, t.high + 3.8, t.z - 0.3, 0.6, 5, 0.6, "steel", detail)
	kit:glow(t.x - 0.5, t.high + 8.8, t.z - 0.5, 1, 1, 1, "red", { detail = true })
	-- Gallery rail, feed pipe, level gauge and three small lamps.
	for _, side in { -1, 1 } do
		kit:box(t.x - 4, t.low + 2.4, t.z + side * (r + 1.3) - 0.15, 8, 0.3, 0.3, "steel", detail)
		kit:box(t.x + side * (r + 1.3) - 0.15, t.low + 2.4, t.z - 4, 0.3, 0.3, 8, "steel", detail)
		for post = -4, 4, 2 do
			kit:box(t.x + post - 0.1, t.low - 0.3, t.z + side * (r + 1.3) - 0.1, 0.2, 2.7, 0.2, "steel", soft)
			kit:box(t.x + side * (r + 1.3) - 0.1, t.low - 0.3, t.z + post - 0.1, 0.2, 2.7, 0.2, "steel", soft)
		end
	end
	kit:box(t.x - 0.7, t.base, t.z - 0.7, 1.4, t.low - t.base, 1.4, "wallSlate", detail)
	for level = 0, 6 do
		local lit = level < 4
		local place = if lit then kit.glow else kit.box
		place(
			kit,
			t.x + 1.4,
			t.low + 2 + level * 1.4,
			t.z + r,
			1.2,
			0.7,
			0.35,
			if lit then "orange" else "trim",
			detail
		)
	end
	kit:light(t.x - 2, t.low - 4, t.z + 6, "lamp", 26, 0.6)
end

-- Cold light from below and behind, so rails, stairs and beams keep an edge against the dark.
local RIMS: { { any } } = {
	{ 45, 30, 46, "white", 30, 0.75 },
	{ 20, 14, 50, "white", 26, 0.8 },
	{ 34, 27, 63, "lamp", 24, 0.7 },
	{ 66, 40, 52, "white", 26, 0.6 },
	{ 88, 43, 28, "white", 26, 0.7 },
	{ 66, 30, 8, "blue", 30, 0.6 },
}
local function rims(kit: Kit)
	kit:group("RimLights")
	for _, l in RIMS do
		kit:light(l[1], l[2], l[3], l[4], l[5], l[6])
	end
end

return function(kit: Kit)
	viaduct(kit)
	highway(kit)
	deck(kit)
	link(kit)
	stairs(kit)
	bridge(kit)
	tank(kit)
	rims(kit)
end
