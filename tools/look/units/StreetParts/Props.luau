--!strict
-- Things standing on the plaza: lamps, monument, food stall, vehicle, planters, benches, crates, bins, fire, barriers.
local Kit = require("../../kit")
local Palette = require("../../palette")
local Plan = require("../../plan")
local Rails = require("../../rails")
local Shapes = require("./Shapes")

type Kit = Kit.Kit

local detail, soft = Shapes.detail, Shapes.soft
local gui = Palette.gui

-- Lamps whose light throws hard shadows. The others only fill.
local SHADOW_LAMPS = { [1] = true, [2] = true, [3] = true, [4] = true }
local LAMP_LIGHT = { range = 40, brightness = 0.65 }

local function lamp(kit: Kit, x: number, z: number, heads: number, shadows: boolean)
	-- Foot with a glowing skirt, then a post that tapers in steps, with collars.
	kit:box(x - 1.75, 0, z - 1.75, 3.5, 0.4, 3.5, "steel")
	kit:glow(x - 1.5, 0.4, z - 1.5, 3, 0.25, 3, "amber", { detail = true })
	kit:box(x - 1.25, 0.65, z - 1.25, 2.5, 2.1, 2.5, "wallBlue", soft)
	kit:box(x - 1.5, 2.75, z - 1.5, 3, 0.5, 3, "trim", soft)
	kit:box(x - 1, 3.25, z - 1, 2, 1.8, 2, "wallSlate", soft)
	kit:box(x - 0.6, 5.05, z - 0.6, 1.2, 4.4, 1.2, "steel", soft)
	kit:box(x - 0.95, 6, z - 0.95, 1.9, 0.4, 1.9, "trimLight", soft)
	kit:box(x - 0.95, 8.6, z - 0.95, 1.9, 0.5, 1.9, "trimLight", soft)
	kit:box(x - 0.75, 9.45, z - 0.75, 1.5, 1, 1.5, "brass", soft)
	local reach = if heads == 3 then 3.2 else 2.5
	-- Arms climb outwards in half-stud steps.
	for _, side in { -1, 1 } do
		for step = 0, 3 do
			local from = 0.5 + step * (reach - 0.4) / 4
			local long = (reach - 0.4) / 4 + 0.25
			kit:box(
				if side > 0 then x + from else x - from - long,
				9.9 + step * 0.5,
				z - 0.4,
				long,
				0.6,
				0.8,
				"brass",
				soft
			)
		end
	end
	local spots = { { -reach, 12 }, { reach, 12 } }
	if heads == 3 then
		table.insert(spots, { 0, 13 })
		kit:box(x - 0.4, 10.45, z - 0.4, 0.8, 2.6, 0.8, "brass", soft)
	end
	for _, spot in spots do
		local cx, y = x + spot[1], spot[2]
		kit:box(cx - 0.75, y - 0.4, z - 0.75, 1.5, 0.4, 1.5, "brass", soft)
		kit:glow(cx - 1, y, z - 1, 2, 0.5, 2, "orangeHot", { detail = true, mirror = true })
		kit:glow(cx - 1.25, y + 0.5, z - 1.25, 2.5, 1.1, 2.5, "lamp", { detail = true, mirror = true })
		kit:glow(cx - 1, y + 1.6, z - 1, 2, 0.4, 2, "amberHot", { detail = true })
		kit:box(cx - 0.75, y + 2, z - 0.75, 1.5, 0.35, 1.5, "brass", soft)
		kit:box(cx - 0.3, y + 2.35, z - 0.3, 0.6, 0.4, 0.6, "brass", soft)
	end
	kit:light(x, 11.2, z, "lamp", LAMP_LIGHT.range, LAMP_LIGHT.brightness, { shadows = shadows })
	kit:haze(x - 4, 8.5, z - 4, 8, 7, 8, "lamp", 14, 14, 0.93)
end

-- Four fins that lean on a core and break off at different heights, over a round stepped basin.
local function monument(kit: Kit)
	kit:group("Monument")
	local m = Plan.monument
	local r = m.radius
	kit:voxels(m.x - r, 0, m.z - r, 1, { r * 2, 3, r * 2 }, function(cx, cy, cz)
		local u, v = cx + 0.5 - r, cz + 0.5 - r
		local far = math.sqrt(u * u + v * v)
		if far > r or (cy == 2 and far < r - 2) or (cy == 1 and far > r - 0.9) then
			return nil
		end
		-- Upright planks: two browns that change every other cell around the ring.
		return if cy < 2 and (cx * 3 + cz * 5) % 7 < 3 then "wallBrown" else "wood"
	end)
	kit:box(m.x - 3.5, 2, m.z - 3.5, 7, 2, 7, "wallSlate")
	kit:box(m.x - 2.5, 4, m.z - 2.5, 5, 2, 5, "wallBlue")
	kit:box(m.x - 1, 6, m.z - 1, 2, 23, 2, "trim")
	kit:box(m.x - 1.5, 29, m.z - 1.5, 3, 1.5, 3, "wallSlate", detail)
	kit:glow(m.x - 0.5, 30.5, m.z - 0.5, 1, 0.6, 1, "cyanHot", { detail = true })
	for index, fin in { { -4, -1, 27 }, { 2.5, -1, 22 }, { -0.75, -4, 18 }, { -0.75, 2.5, 25 } } do
		local alongX = index <= 2
		for step = 0, 4 do
			local high = fin[3] / 5
			local lean = step * 0.3 * (if index % 2 == 1 then 1 else -1)
			local fx = m.x + fin[1] + (if alongX then lean else 0)
			local fz = m.z + fin[2] + (if alongX then 0 else lean)
			kit:box(
				fx,
				4 + step * high,
				fz,
				1.5,
				high,
				if alongX then 2 else 1.5,
				if step % 2 == 0 then "wallBlue" else Shapes.shade("wallBlue", 1.35)
			)
		end
		kit:box(m.x + fin[1] - 0.25, 4, m.z + fin[2] - 0.25, 2, 0.8, 2.5, "trimLight", detail)
	end
	for _, y in { 11, 19 } do
		kit:box(m.x - 4.6, y, m.z - 4.6, 9.2, 0.6, 0.6, "steel", detail)
		kit:box(m.x - 4.6, y, m.z + 4, 9.2, 0.6, 0.6, "steel", detail)
		kit:box(m.x - 4.6, y, m.z - 4, 0.6, 0.6, 8, "steel", detail)
		kit:box(m.x + 4, y, m.z - 4, 0.6, 0.6, 8, "steel", detail)
	end
	-- Ties from the core out to both rings.
	for _, y in { 11.1, 19.1 } do
		kit:box(m.x - 4.3, y, m.z - 0.2, 8.6, 0.4, 0.4, "steel", detail)
	end
	for _, side in { -1.3, 1.05 } do
		kit:glow(m.x + side, 6, m.z + 1, 0.25, 21, 0.25, "blue", { detail = true, mirror = true })
	end
	kit:light(m.x + 1, 6, m.z + 7.5, "blue", 24, 0.8)
end

local function stall(kit: Kit)
	kit:group("Stall")
	local x, z = -43, -1
	local wide, deep = 13, 7
	-- Counter: recessed base on skids, overhanging top with a lit edge.
	kit:box(x + 1, 0, z + 1, 2, 0.8, deep - 2, "steel")
	kit:box(x + wide - 3, 0, z + 1, 2, 0.8, deep - 2, "steel")
	kit:box(x + 0.8, 0.8, z + 1.2, wide - 1.6, 2.4, deep - 2.4, "wallBlue")
	for rib = 0, 6 do
		kit:box(x + 1.4 + rib * 1.6, 1.1, z + deep - 1.2, 0.8, 1.8, 0.25, "wallSlate", soft)
	end
	kit:box(x + 0.4, 3.2, z + 0.4, wide - 0.8, 0.4, deep - 0.8, "wallPale")
	for _, edge in
		{
			{ 0, 0, wide, 0.4 },
			{ 0, deep - 0.4, wide, 0.4 },
			{ 0, 0.4, 0.4, deep - 0.8 },
			{ wide - 0.4, 0.4, 0.4, deep - 0.8 },
		}
	do
		kit:box(x + edge[1], 3.1, z + edge[2], edge[3], 0.65, edge[4], "steelRed", detail)
	end
	kit:glow(x + 1.6, 0.45, z + deep - 1, 3.4, 0.25, 0.2, "orange", { detail = true, mirror = true })
	kit:glow(x + 7.4, 0.45, z + deep - 1, 4, 0.25, 0.2, "orange", { detail = true, mirror = true })
	kit:glow(x + 3, 0.45, z + 0.9, 7, 0.25, 0.2, "orange", { detail = true, mirror = true })
	-- On the counter: grill, jars, bowls, a tray of coloured food, a till.
	kit:box(x + 1, 3.6, z + 1, 3, 1.8, 2.4, "trim", detail)
	kit:glow(x + 1.3, 5.4, z + 1.3, 2.4, 0.15, 1.8, "orangeHot", { detail = true })
	for bar = 0, 3 do
		kit:box(x + 1.3 + bar * 0.65, 5.55, z + 1.1, 0.25, 0.2, 2.2, "steel", soft)
	end
	kit:box(x + 9.6, 3.6, z + 1.2, 2.2, 2, 1.8, "wallGrey", detail)
	kit:panel("+z", x + 9.8, 4, z + 3, 1.8, 1.2, {
		{ u = 0, v = 0, w = 1.8, h = 0.5, colour = gui.mint },
		{ u = 0, v = 0.7, w = 1, h = 0.4, colour = gui.cream },
	})
	for index, colour in { "steelRed", "brass", "wallPale", "leaf", "brass", "steelRed", "wallRust" } do
		kit:box(
			x + 4.6 + index * 0.62,
			3.6,
			z + 0.9 + index % 2 * 0.3,
			0.5,
			0.8 + index % 3 * 0.35,
			0.5,
			colour,
			soft
		)
	end
	kit:box(x + 4.4, 3.6, z + 3.8, 4.6, 0.3, 2, "steel", detail)
	for item = 0, 9 do
		kit:box(
			x + 4.6 + item % 5 * 0.88,
			3.9,
			z + 4 + item // 5 * 0.85,
			0.6,
			0.35 + item % 3 * 0.15,
			0.6,
			({ { 214, 96, 40 }, { 190, 48, 44 }, { 120, 150, 60 }, { 224, 170, 70 } })[item * 7 % 4 + 1],
			soft
		)
	end
	-- Canopy on four posts, stepped, tilted towards the plaza.
	for _, post in { { 0.6, 0.6 }, { wide - 1, 0.6 }, { 0.6, deep - 1 }, { wide - 1, deep - 1 } } do
		kit:box(x + post[1], 0, z + post[2], 0.4, 9.6, 0.4, "steel")
	end
	for step = 0, 4 do
		kit:box(
			x - 1.5,
			9.4 + step * 0.35,
			z - 1.5 + step * 2,
			wide + 3,
			0.5,
			2.1,
			if step % 2 == 0 then "wallRust" else Shapes.shade("wallRust", 1.35),
			{ shadow = true }
		)
	end
	kit:box(x - 1.8, 10.6, z + 8.5, wide + 3.6, 0.5, 0.4, "trimLight", detail)
	kit:glow(x - 1.3, 10.4, z + 8.4, wide + 2.6, 0.2, 0.3, "lampSoft", { detail = true, mirror = true })
	kit:glow(x + 3.5, 9.5, z + 2, 6, 0.25, 2, "amberHot", { detail = true, mirror = true })
	-- Chimney with a cap, crooked by one step.
	kit:box(x + 2, 9.8, z + 1.4, 1.2, 3, 1.2, "steel", detail)
	kit:box(x + 2.4, 12.8, z + 1.4, 1.2, 2, 1.2, "steel", detail)
	kit:box(x + 2, 14.8, z + 1, 2, 0.4, 2, "trimLight", detail)
	-- String lights from the canopy to the lamp post.
	local from, to = { x + wide + 1, 10.9, z + 7 }, { -24, 9, 23.5 }
	Rails.cable(kit, from, to, 2.4, 0.2, "black")
	for bulb = 1, 6 do
		local a = bulb / 7
		kit:glow(
			from[1] + (to[1] - from[1]) * a - 0.25,
			from[2] + (to[2] - from[2]) * a - 2.4 * 4 * a * (1 - a) - 0.55,
			from[3] + (to[3] - from[3]) * a - 0.25,
			0.5,
			0.6,
			0.5,
			if bulb % 3 == 0 then "orange" else "amberHot",
			{ detail = true, mirror = true }
		)
	end
	kit:light(x + 6.5, 8.6, z + 3.2, "lamp", 26, 1.3, { shadows = true })
	kit:haze(x + 1, 4, z, 11, 5, 8, "lamp", 9, 10, 0.93)
	-- Stools in front.
	for _, seat in { { 1.8, 8.8 }, { 5.2, 9.3 }, { 9.6, 8.7 } } do
		kit:box(x + seat[1] + 0.4, 0, z + seat[2] + 0.4, 0.5, 1.8, 0.5, "steel", detail)
		kit:box(x + seat[1], 1.8, z + seat[2], 1.3, 0.4, 1.3, "steelRed")
	end
end

-- Parked hauler: long stepped bonnet, low cabin, two lift pods at the back, cyan light under the sill.
local function vehicle(kit: Kit)
	kit:group("Vehicle")
	local cell = 0.5
	local long, high, wide = 36, 12, 16
	local x0, y0, z0 = 4, 0.8, -21.5
	kit:voxels(x0, y0, z0, cell, { long, high, wide }, function(x, y, z)
		local side = math.min(z, wide - 1 - z)
		-- Roof line along the length, nose at x = 0.
		local roof = if x < 2
			then 4
			elseif x < 10 then 5
			elseif x < 15 then 5 + (x - 9)
			elseif x < 24 then 10
			elseif x < 29 then 10 - (x - 23) // 2
			else 7
		if y > roof or (y > 6 and side < 2) or (y > 4 and x < 24 and side < 1) then
			return nil
		end
		if y == 0 and (x < 3 or x > 32 or side < 1) then
			return nil
		end
		if side == 0 and (x < 2 or x > 34) then
			return nil
		end
		local glass = y > 5
			and y < 10
			and ((x >= 10 and x < 15) or (side <= 2 and x > 15 and x < 23 and x ~= 19))
		if glass then
			return "black"
		elseif y == 1 and side == 0 and x > 6 and x < 27 then
			return "!teal"
		elseif y <= 1 then
			return "trim"
		elseif x > 25 and y > 2 and y < 7 and side < 2 and x % 2 == 0 then
			return "steel"
		elseif y == 4 and x < 24 then
			return "wallPale"
		elseif x == 6 or x == 24 or (y == 2 and side == 0) then
			return "trimLight"
		end
		return if y < 4 then "steelRed" else "brass"
	end)
	-- Pods, bumper, lamps, tail lights, aerial, roof rack.
	for _, z in { z0 - 1, z0 + 7 } do
		kit:box(x0 + 12.5, y0 + 0.5, z, 6, 2.6, 2, "wallSlate")
		kit:box(x0 + 13, y0 + 3.1, z + 0.25, 4.5, 0.4, 1.5, "trimLight", detail)
		kit:box(x0 + 18.5, y0 + 0.8, z + 0.25, 0.5, 2, 1.5, "trim", detail)
		kit:glow(x0 + 19, y0 + 1.1, z + 0.5, 0.2, 1.4, 1, "orangeHot", { detail = true, mirror = true })
	end
	for slot = 0, 4 do
		kit:glow(
			x0 + 13 + slot * 0.9,
			y0 + 1.2,
			z0 + 9,
			0.4,
			1.2,
			0.15,
			"teal",
			{ detail = true, mirror = true }
		)
	end
	kit:box(x0 - 0.8, y0 + 0.6, z0 + 0.5, 0.8, 0.6, 7, "steel")
	for _, z in { 0.8, 5.7 } do
		kit:glow(x0 - 0.15, y0 + 1.6, z0 + z, 0.2, 0.6, 1.5, "lampSoft", { detail = true })
	end
	kit:box(x0 + 9.2, y0 + 4.6, z0 + 5.3, 1.1, 1.4, 0.6, "trim", soft)
	kit:glow(x0 + 9, y0 + 6, z0 + 5.2, 1.5, 0.25, 0.8, "amber", { detail = true })
	kit:box(x0 + 11.5, y0 + 4.8, z0 + 1.6, 0.25, 3.8, 0.25, "steel", soft)
	kit:box(x0 + 13, y0 + 5, z0 + 2.5, 3, 0.8, 3, "wood", detail)
	for _, x in { 2, 14 } do
		kit:box(x0 + x, 0, z0 + 1.5, 1.5, 0.9, 1, "steel", detail)
		kit:box(x0 + x, 0, z0 + 5.5, 1.5, 0.9, 1, "steel", detail)
	end
	kit:light(x0 + 8, 0.9, z0 + 10, "cyan", 14, 2)
end

-- Long planter with a lit rim, soil, shrubs and perhaps a tree. Its edge is a seat.
local function planter(
	kit: Kit,
	x: number,
	z: number,
	w: number,
	d: number,
	rim: string,
	trees: { { number } },
	seed: number
)
	kit:box(x, 0, z, w, 1, d, "wallSlate")
	kit:box(x + 0.4, 1, z + 0.4, w - 0.8, 0.8, d - 0.8, "wallGrey")
	for _, edge in
		{
			{ 0, 0, w, 0.9 },
			{ 0, d - 0.9, w, 0.9 },
			{ 0, 0.9, 0.9, d - 1.8 },
			{ w - 0.9, 0.9, 0.9, d - 1.8 },
		}
	do
		kit:box(x + edge[1], 1.8, z + edge[2], edge[3], 0.5, edge[4], "wood")
	end
	-- Light line under the seat, broken at the corners.
	kit:glow(x + 0.8, 1.45, z + d - 0.4, w - 1.6, 0.3, 0.2, rim, { detail = true, mirror = true })
	kit:glow(x + 0.8, 1.45, z + 0.2, w - 1.6, 0.3, 0.2, rim, { detail = true })
	kit:glow(x + 0.2, 1.45, z + 0.8, 0.2, 0.3, d - 1.6, rim, { detail = true })
	kit:glow(x + w - 0.4, 1.45, z + 0.8, 0.2, 0.3, d - 1.6, rim, { detail = true })
	local across, along = math.floor(w - 2), math.floor(d - 2)
	kit:voxels(x + 1, 1.8, z + 1, 1, { across, 2, along }, function(cx, cy, cz)
		local grown = Shapes.hash(cx + seed, 0, cz)
		if cy == 0 then
			return if grown > 0.5 then "leaf" else "groundDark"
		end
		return if grown > 0.78 then "leaf" else nil
	end, { detail = true })
	for index, tree in trees do
		local tx, tz, high = tree[1], tree[2], tree[3]
		kit:box(tx - 0.6, 2, tz - 0.6, 1.2, high * 0.55, 1.2, "wood")
		kit:box(tx - 0.2, 2 + high * 0.55, tz - 0.8, 1, high * 0.45, 1, "wood", detail)
		kit:box(tx + 0.6, 2 + high * 0.5, tz - 0.4, 1.6, 0.6, 0.6, "wood", soft)
		Shapes.foliage(kit, tx, 1 + high, tz, 3, 5, seed + index)
		Shapes.foliage(kit, tx + 2, high - 0.5, tz + 1, 2, 3, seed + index + 9)
	end
end

local function bench(kit: Kit, axis: "x" | "z", x: number, floor: number, z: number, long: number)
	local function piece(
		along: number,
		y: number,
		across: number,
		length: number,
		high: number,
		deep: number,
		colour: string,
		solid: boolean?
	)
		if axis == "x" then
			kit:box(x + along, floor + y, z + across, length, high, deep, colour, { detail = not solid })
		else
			kit:box(x + across, floor + y, z + along, deep, high, length, colour, { detail = not solid })
		end
	end
	piece(0.5, 0, 0.3, 0.6, 1.5, 1.8, "steel")
	piece(long - 1.1, 0, 0.3, 0.6, 1.5, 1.8, "steel")
	for slat = 0, 2 do
		piece(0, 1.5, 0.1 + slat * 0.75, long, 0.35, 0.6, "wood", slat == 1)
	end
	piece(0, 2.3, -0.2, long, 0.5, 0.35, "wood")
	piece(0, 3.1, -0.4, long, 0.5, 0.35, "wood")
	piece(0.7, 1.5, -0.1, 0.4, 2, 0.3, "steel")
	piece(long - 1.1, 1.5, -0.1, 0.4, 2, 0.3, "steel")
end

local function crate(
	kit: Kit,
	x: number,
	y: number,
	z: number,
	size: number,
	colour: string,
	tagged: boolean?
)
	kit:box(x, y, z, size, size * 0.85, size, colour)
	local top = y + size * 0.85
	kit:box(x - 0.1, top - 0.35, z - 0.1, size + 0.2, 0.35, size + 0.2, Shapes.shade(colour, 1.3), soft)
	kit:box(
		x + size * 0.42,
		y,
		z + size,
		size * 0.16,
		size * 0.85 - 0.4,
		0.15,
		Shapes.shade(colour, 0.7),
		soft
	)
	if tagged then
		kit:box(x + size * 0.62, y + size * 0.3, z + size, size * 0.24, size * 0.2, 0.18, "wallPale", soft)
	end
end

local function clutter(kit: Kit)
	kit:group("Clutter")
	-- Delivery pile by the shutter, sacks beside it.
	for _, c in
		{
			{ -53, 0.5, 24, 3 },
			{ -49.5, 0.5, 25, 2.5 },
			{ -52.6, 3.05, 24.4, 2.2 },
			{ -52.5, 0.5, 28, 2.6 },
			{ -49.4, 0.5, 28.4, 1.8 },
			{ -38, 0, -52, 2.6 },
			{ -35, 0, -51.4, 2 },
			{ -37.6, 2.2, -51.6, 1.8 },
			{ 26, 0, -60, 3 },
			{ 27, 2.55, -59.6, 2 },
			{ 23.4, 0, -58.6, 2 },
			{ 7, 0.5, -110, 2.6 },
			{ 3.8, 0.5, -109.4, 2 },
			{ 74.6, 36, -66, 2.6 },
			{ 77.6, 36, -67, 2 },
			{ 74.8, 38.2, -65.6, 1.8 },
			{ 85, 36, -16.6, 1.8 },
			{ -88, 0, 34, 6 },
			{ -80, 0, 36, 5 },
			{ -87, 5.1, 34.4, 4 },
			{ -104, 0, 44, 7 },
		} :: { { number } }
	do
		local pick = Shapes.hash(c[1], c[2], c[3])
		crate(
			kit,
			c[1],
			c[2],
			c[3],
			c[4],
			if pick > 0.6 then "wood" elseif pick > 0.3 then "wallGrey" else "wallRust",
			pick > 0.45
		)
	end
	for index, s in { { -47.5, 23 }, { -46.8, 21 }, { -48.8, 21.6 }, { -31, -51 }, { 21, -61 }, { -6, -109 } } do
		local y = if s[1] < -46 or s[2] < -106 then 0.5 else 0
		kit:box(s[1], y, s[2], 1.8, 1.1, 1.6, "black", detail)
		kit:box(s[1] + 0.3, y + 1.1, s[2] + 0.2, 1.2, 0.5, 1, "trim", soft)
		kit:box(
			s[1] + 0.7,
			y + 1.6,
			s[2] + 0.5,
			0.4,
			0.3,
			0.4,
			if index % 2 == 0 then "steelRed" else "wallPale",
			soft
		)
	end
	-- Bins with a lit slot.
	for _, b in { { -40, 25 }, { 28.4, 10 }, { -41, -66 }, { 28, -92 } } do
		kit:box(b[1], 0, b[2], 2, 3, 1.6, "wallSlate")
		kit:box(b[1] - 0.2, 3, b[2] - 0.2, 2.4, 0.5, 2, "trimLight", detail)
		kit:box(b[1] + 0.3, 2.1, b[2] + 1.6, 1.4, 0.5, 0.15, "black", soft)
		kit:glow(b[1] + 0.3, 1.2, b[2] + 1.6, 0.5, 0.3, 0.12, "mint", { detail = true })
	end
	-- Fire in a barrel, with a pool of its own light.
	local fx, fz = -36, -76
	kit:voxels(fx, 0, fz, 0.5, { 5, 6, 5 }, function(cx, cy, cz)
		local edge = (cx == 0 or cx == 4) and (cz == 0 or cz == 4)
		if edge or (cy == 5 and cx > 0 and cx < 4 and cz > 0 and cz < 4) then
			return nil
		end
		return if cy == 2 or cy == 4 then "steelRed" else "trim"
	end)
	for _, flame in
		{
			{ 0.6, 2.5, 0.6, 1.3, 0.6, "orangeHot" },
			{ 0.9, 3.1, 0.7, 0.8, 0.9, "orange" },
			{ 0.7, 3.7, 0.9, 0.5, 0.6, "amberHot" },
			{ 1.2, 4.3, 0.9, 0.35, 0.5, "orange" },
			{ 1.3, 4.75, 1.1, 0.25, 0.3, "orange" },
		}
	do
		kit:glow(
			fx + flame[1] :: number,
			flame[2] :: number,
			fz + flame[3] :: number,
			flame[4] :: number,
			flame[5] :: number,
			flame[4] :: number,
			flame[6] :: string,
			{ detail = true, mirror = true }
		)
	end
	kit:light(fx + 1.2, 4.6, fz + 1.2, "orange", 24, 1.8)
	kit:haze(fx - 1, 3, fz - 1, 4, 5, 4, "orange", 7, 8, 0.93)
	-- Striped barriers around a hole in the works, cones made of steps.
	for _, b in { { 3, -70, 6 }, { 10.5, -73, 5 } } do
		kit:box(b[1], 0, b[2], 0.5, 3, 0.8, "steel", detail)
		kit:box(b[1] + b[3] - 0.5, 0, b[2], 0.5, 3, 0.8, "steel", detail)
		for stripe = 0, b[3] - 1 do
			kit:box(
				b[1] + stripe,
				2,
				b[2] + 0.2,
				1,
				0.9,
				0.4,
				if stripe % 2 == 0 then "paint" else "steelRed",
				{ detail = stripe % 2 == 0 }
			)
		end
		kit:glow(b[1] + 0.1, 3, b[2] + 0.2, 0.4, 0.5, 0.4, "amberHot", { detail = true })
	end
	for _, c in { { 1, -67.5 }, { 17, -71 }, { -31.5, 45 } } do
		kit:box(c[1], 0, c[2], 1.4, 0.2, 1.4, "steelRed", detail)
		kit:box(c[1] + 0.3, 0.2, c[2] + 0.3, 0.8, 0.7, 0.8, { 170, 70, 34 }, detail)
		kit:box(c[1] + 0.4, 0.9, c[2] + 0.4, 0.6, 0.4, 0.6, "wallPale", soft)
		kit:box(c[1] + 0.5, 1.3, c[2] + 0.5, 0.4, 0.5, 0.4, { 170, 70, 34 }, soft)
	end
	-- Info pillar with a small screen, and bollards along the kerb.
	kit:box(-28, 0, -8, 2.4, 0.5, 1.6, "steel")
	kit:box(-27.8, 0.5, -7.8, 2, 5.5, 1.2, "wallSlate")
	kit:box(-28, 6, -8, 2.4, 0.4, 1.6, "trimLight", detail)
	for _, face in { "+z", "-z" } do
		kit:panel(face :: any, -27.6, 2.6, if face == "+z" then -6.6 else -7.8, 1.6, 2.8, {
			{ u = 0, v = 0, w = 1.6, h = 2.8, colour = { 18, 62, 84 } },
			{ u = 0.2, v = 2, w = 0.8, h = 0.5, colour = gui.cyan },
			{ u = 0.2, v = 1.4, w = 1.2, h = 0.2, colour = gui.mint },
			{ u = 0.2, v = 1, w = 0.9, h = 0.2, colour = gui.mint },
			{ u = 0.2, v = 0.3, w = 0.5, h = 0.5, colour = gui.amber },
			{ u = 0.9, v = 0.3, w = 0.5, h = 0.3, colour = gui.orange },
		}, { mirror = true })
	end
	for _, z in { 36, 31, 17, 11, -27, -33, -38, -58, -71, -83, -97 } do
		kit:box(-44.4, 0, z, 0.8, 2.4, 0.8, "steel")
		kit:box(-44.6, 2.4, z - 0.2, 1.2, 0.4, 1.2, "trimLight", detail)
		if z % 3 == 0 then
			kit:glow(-44.5, 2, z - 0.1, 1, 0.2, 1, "orange", { detail = true })
		end
	end
end

local function edges(kit: Kit)
	kit:group("PlazaRails")
	local plaza = Plan.plaza
	local east, south = plaza.x + plaza.w, plaza.z + plaza.d
	-- East rail along the drop, in unequal runs with stone posts, and the south rail.
	local z = plaza.z - 2
	for index, long in { 21, 34, 17, 38, 26 } do
		kit:box(east - 1.6, 0, z, 1.6, 4.4, 1.6, "wallGrey")
		kit:box(east - 1.8, 4.4, z - 0.2, 2, 0.4, 2, "trimLight", detail)
		if index % 2 == 1 then
			kit:glow(east - 1.7, 3.6, z - 0.1, 1.8, 0.3, 1.8, "amber", { detail = true })
		end
		-- From one stone post into the next.
		local open = if index == 5 then "post" else "wall"
		Rails.run(kit, {
			{ east - 0.8, 0, z + 1.4 },
			{ east - 0.8, 0, if index == 5 then south - Rails.edge else z + long + 0.2 },
		}, { gap = 6, from = "wall", to = open })
		z += long
	end
	local west = Plan.podium.x + Rails.edge
	Rails.run(
		kit,
		{ { east - 0.8, 0, south - Rails.edge }, { west, 0, south - Rails.edge }, { west, 0, 28 } },
		{ gap = 8, from = "joined" }
	)
	-- Low lit kerb along the drop.
	kit:box(east - 3.2, 0, plaza.z, 0.6, 0.4, 136, "kerb")
end

return function(kit: Kit)
	kit:group("Lamps")
	for index, post in Plan.lamps do
		lamp(kit, post.x, post.z, post.heads, SHADOW_LAMPS[index] or false)
	end
	monument(kit)
	stall(kit)
	vehicle(kit)
	kit:group("Planters")
	planter(kit, 23, 23, 5, 10, "amber", {}, 3)
	planter(kit, 20.5, -52, 7, 12, "amber", { { 24, -47, 9 } }, 11)
	planter(kit, -42, -46, 6, 15, "pink", { { -39, -42, 10 }, { -39.4, -35, 8 } }, 21)
	planter(kit, -14, -92, 16, 6, "amber", { { -10, -89, 10 }, { 0, -89, 8 } }, 31)
	planter(kit, -43, 40, 7, 13, "pink", { { -39.5, 47, 10 } }, 41)
	kit:group("Benches")
	bench(kit, "z", 20.4, 0, 24, 8)
	bench(kit, "x", -33, 0, 26.5, 7)
	bench(kit, "z", -32.5, 0, -44, 9)
	bench(kit, "x", -4, 0, -84, 8)
	bench(kit, "z", 78.8, Plan.floor.deck, 12, 8)
	clutter(kit)
	edges(kit)
end
