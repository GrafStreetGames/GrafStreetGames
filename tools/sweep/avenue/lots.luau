--!strict
-- The lots of the avenue team. Closed lots: smooth fronts and roofs. Crossing lots: two grand lobbies from the
-- headquarters kit (V1, S3) and two simpler two-storey lobbies (V2, S4), each with a plain room on top.
local r = require("@lune/roblox")

local Draw = require("../parts/SketchDraw")
local Facade = require("./facade")
local Frame = require("../frame")
local Headquarters = require("../../city/parts/Headquarters")
local Lift = require("../parts/Lift")
local Look = require("../look")
local Shape = require("./shape")
local Signs = require("./signs")

local V, CF = r.Vector3, r.CFrame

local ROOF, FLOOR, STONE = { 62, 64, 72 }, { 120, 114, 106 }, { 52, 52, 60 }
local GOLD, LAMP = { 172, 132, 76 }, { 255, 222, 176 }
local GLOW = { material = "Neon", solid = false, shadow = false }

local TONES = Draw.TONES

local Lots = {}

-- The sketch's dark tones are black in the shade of the avenue: lift them until joints and edges can be read.
local function toned(name: string): any
	local tone = TONES[name]
	local function lift(c: { number }): { number }
		local light = (c[1] + c[2] + c[3]) / 3
		local t = math.clamp((140 - light) / 140, 0, 1) * 0.55
		return { c[1] + (168 - c[1]) * t, c[2] + (162 - c[2]) * t, c[3] + (156 - c[3]) * t }
	end
	return { wall = lift(tone.wall), deep = tone.deep, trim = lift(tone.trim) }
end
Lots.toned = toned

local function upOf(lot: any): any
	return lot.up or { style = "band", tone = "slate", top = 46 }
end

-- A wide face cut into parts of at most 34, so that a long straight front has a rhythm of piers.
local function split(face: any): { any }
	local n = math.ceil(face.w / 34)
	local each = face.w / n
	local list = {}
	for i = 1, n do
		table.insert(list, {
			f = face.f * CF.new(-face.w / 2 + (i - 0.5) * each, 0, 0),
			w = each,
			side = face.side,
			i = face.i,
		})
	end
	return list
end

-- The pieces of a lot with the two ends drawn in by 0.1, so that a slab never shares the plane of an end wall.
local function within(lot: any): { any }
	local list = Shape.pieces(lot)
	for i, p in list do
		local less = table.clone(p)
		if i == 1 or i == #list then
			less.w0, less.w1 = p.w0 - 0.1, p.w1 - 0.1
		end
		list[i] = less
	end
	return list
end

local function roof(k: any, lot: any, group: string, za: number?, zb: number?, y: number)
	for _, p in within(lot) do
		Shape.slab(k, p, group, "roof", (za or p.z0) + 0.1, (zb or p.z1) - 0.1, y - 1.5, y - 0.05, ROOF)
	end
end

-- The closed mass from `foot` to the top, set back by 10 in its upper third.
local function tower(k: any, lot: any, group: string, foot: number, up: any, seed: number)
	local tone = toned(up.tone)
	local top = up.top
	if top < foot + 8 then
		return
	end
	local mid = if top > 150 then foot + (top - foot) * 0.6 else top
	for n, face in Shape.faces(lot) do
		for m, part in split(face) do
			Facade.upper(k, part.f, group, part.w, foot, mid, up, tone, seed * 13 + n * 5 + m)
		end
	end
	roof(k, lot, group, nil, nil, mid)
	if mid < top then
		local z1 = if lot.kind == "arc" then lot.r1 else lot.r0 + lot.l
		for n, face in Shape.faces(lot, lot.r0 + 10, z1 - 10) do
			for m, part in split(face) do
				Facade.upper(k, part.f, group, part.w, mid, top, up, tone, seed * 17 + n * 3 + m)
			end
		end
		roof(k, lot, group, lot.r0 + 10, z1 - 10, top)
	end
end

-- Walls to run on keep one plain plane: N4 and V1 on the avenue, V2's back, S3 on the C back street.
local RUN: { [string]: { any } } =
	{ N4 = { "out", 1, 3 }, V1 = { "out", 1, 4 }, V2 = { "out", 1, 3 }, S3 = { "in", 1, 4 } }

function Lots.closed(k: any, lot: any, seed: number)
	local base = lot.id:gsub("t$", "")
	local group = if base == "N4" then `{lot.id}/1` else `{lot.id}_greybox/1`
	local up = upOf(lot)
	local tone = toned(up.tone)
	local street = math.min(46, math.max(up.top, 40))
	for n, face in Shape.faces(lot) do
		for m, part in split(face) do
			local kinds = { "door", "window", "plain" }
			local kind = kinds[(n + m + seed) % 3 + 1]
			-- Run walls of closed lots and P6's piece stay plain.
			if base == "N4" and face.side == "out" then
				kind = "plain"
			end
			Facade.street(k, part.f, group, part.w, street, tone, kind, seed + n * 7 + m)
		end
	end
	if up.top <= 54 then
		roof(k, lot, group, nil, nil, street)
	else
		tower(k, lot, group, street, up, seed)
	end
end

---------------------------------------------------------------------------------------------------- crossing lots

-- What a face of a crossing lot has on one storey. `door`: the place along the face of a way through.
type Storey = { kind: string, door: number? }

local function storey(k: any, f: any, group: string, w: number, y: number, tone: any, s: Storey)
	local h = w / 2
	local function box(name, x0, y0, z0, x1, y1, z1, rgb, o: any?)
		return Shape.box(k, f, group, name, x0, y0, z0, x1, y1, z1, rgb, o)
	end
	local function fill(x0: number, x1: number)
		if x1 - x0 < 0.3 then
			return
		end
		if s.kind == "glass" then
			box("sill", x0, y, 0, x1, y + 3, 2, tone.wall)
			Shape.glass(k, f, group, x0, x1, y + 3, y + 12)
		else
			box("wall", x0, y, 0, x1, y + 12, 2, tone.wall)
		end
	end
	local door = s.door
	if door then
		fill(-h + 1.5, door - 5)
		fill(door + 5, h - 1.5)
		box("door head", door - 5, y + 10, 0, door + 5, y + 12, 2, GOLD, { material = "Metal" })
	else
		fill(-h + 1.5, h - 1.5)
	end
end

-- The shell of one face from the floor at `from` to the roof: piers, floor bands, and each storey as `what` says.
local function shell(k: any, f: any, group: string, w: number, tone: any, what: { [number]: Storey })
	if w < 4 then
		return
	end
	local h = w / 2
	local foot = if what[28] then 28 elseif what[42] then 42 else 56
	local function box(name, x0, y0, z0, x1, y1, z1, rgb)
		return Shape.box(k, f, group, name, x0, y0, z0, x1, y1, z1, rgb)
	end
	box("pier", -h, foot, 0, -h + 1.5, 68, 2.4, tone.trim)
	box("pier", h - 1.5, foot, 0, h, 68, 2.4, tone.trim)
	for _, y in { 28, 42, 56 } do
		local s = what[y]
		if s then
			storey(k, f, group, w, y, tone, s)
			if y < 56 then
				box("band", -h + 1.5, y + 12, 0, h - 1.5, y + 14, 2, tone.trim)
			end
		end
	end
	box("band", -h, 68, 0, h, 73, 2.4, tone.wall)
end

-- A lamp tile in a ceiling with its light.
local function lamp(k: any, f: any, group: string, x: number, y: number, z: number)
	local part = Shape.box(k, f, group, "lamp", x - 2.5, y - 0.3, z - 1, x + 2.5, y, z + 1, LAMP, GLOW)
	k.light(part, LAMP, 40, 1.3)
end

local MARKS = {
	TESSUM = { "#####", "..#..", "#.#.#", "..#..", ".###." },
	ORVANE = { ".###.", "#...#", "#.#.#", "#...#", ".###." },
}

-- V1 and S3: the kit's two-storey lobby behind one front, and one room over the whole lot.
local function headquarters(k: any, lot: any, tone: any, seed: number)
	local base = lot.id:gsub("t$", "")
	local group = `{lot.id}{if base == "V1" then "" else "_greybox"}/1`
	local outward = base == "S3"
	local middle = lot.a0 + lot.n * lot.step / 2
	local company = if (base == "V1") == (lot.half == 1) then "TESSUM" else "ORVANE"
	local width, depth, bow = if outward then 96 else 75, 72, if outward then 1.8 else -3.8
	local radius = if outward then lot.r1 else lot.r0
	local at = Frame.at(lot.c, middle)
	local front = if outward
		then at * CF.new(0, 28.04, radius - bow) * CF.Angles(0, math.pi, 0)
		else at * CF.new(0, 28.04, radius + bow)
	-- The kit's dark stone lifted for the shade of this side, so that an enemy is seen against it.
	local style = table.clone(Headquarters.styles[company]) :: any
	for _, key in { "wall", "upper", "floor", "stone" } do
		local c = style[key]
		style[key] = { c[1] + 40, c[2] + 38, c[3] + 36 }
	end
	style.bright *= 1.7
	Headquarters.lobby(k, front, {
		width = width,
		depth = depth,
		storeys = 2,
		bow = bow,
		style = style,
		mark = MARKS[company],
		centrepiece = if company == "TESSUM" then "stack" else "ring",
		pad = 0,
	})
	-- The lift in the kit's core, its face a hair in front of the core's wall (depth - 15).
	local face = front * CF.new(0, 0, depth - 2 - Headquarters.SHAFT - 2 - 0.05)
	Lift.clear(k, face)
	Lift.put(k, face, {
		name = lot.id,
		stops = {
			{ y = 0, name = "Lobby", doors = { "front" } },
			{ y = 14, name = "Gallery", doors = { "front" } },
		},
		accent = style.accent,
	})

	-- The half angle that the lobby's front takes of the arc.
	local half = math.deg(math.atan((width / 2) / radius))
	local hqSide = if outward then "out" else "in"
	local back = if outward then radius - bow - depth else radius + bow + depth

	local n = lot.n
	for _, face in Shape.faces(lot) do
		local i = face.i
		if face.side == "end" then
			-- Ends: a way into the corridor behind the lobby, past P5 on S3's first end.
			local depthAt = if not outward
				then (back + lot.r1) / 2 - 1
				elseif i == 0 then lot.r1 - 9
				else (lot.r0 + lot.r1) / 2
			local x = (face :: any).x(depthAt)
			shell(k, face.f, group, face.w, tone, {
				[28] = { kind = "solid", door = x },
				[42] = { kind = "solid" },
				[56] = { kind = "glass" },
			})
			continue
		end
		local what: { [number]: Storey } = {
			[28] = { kind = "solid" },
			[42] = { kind = "solid" },
			[56] = { kind = "glass" },
		}
		if face.side == hqSide then
			-- Only beside the lobby's own front.
			local a = lot.a0 + (i - 1) * lot.step
			local b = a + lot.step
			local sign = if outward then 1 else -1
			local function x(angle: number): number
				return sign * radius * math.tan(math.rad(angle - a - lot.step / 2))
			end
			shell(k, face.f, group, face.w, tone, { [56] = { kind = "glass" } })
			for _, part in { { a, math.min(b, middle - half) }, { math.max(a, middle + half), b } } do
				if part[2] - part[1] > 0.2 then
					local x0, x1 = x(part[1]), x(part[2])
					if x0 > x1 then
						x0, x1 = x1, x0
					end
					local f = face.f * CF.new((x0 + x1) / 2, 0, 0)
					shell(k, f, group, x1 - x0, tone, { [28] = what[28], [42] = { kind = "glass" } })
				end
			end
		else
			-- V1's bridge door on the avenue side, at the floor of the room on top.
			if base == "V1" and i == n then
				what[56] = { kind = "glass", door = 7.1 }
			end
			shell(k, face.f, group, face.w, tone, what)
		end
	end

	-- The floor of the room on top, outside the lobby's own ceiling: the band behind it and the two sides.
	local za, zb = if outward then lot.r0 + 0.1 else back - 1, if outward then back + 1 else lot.r1 - 0.1
	for _, p in Shape.pieces(lot) do
		Shape.slab(k, p, group, "floor", za, zb, 55, 55.96, FLOOR)
	end
	-- In the lobby's frame the end line runs from x0 at its front to x1 at its back. `front` stands at y 28.04.
	local open = math.tan(math.rad(lot.n * lot.step / 2))
	local x0 = (if outward then radius - bow else radius + bow) * open
	local x1 = (if outward then radius - bow - depth else radius + bow + depth) * open
	for _, side in { -1, 1 } do
		Shape.trap(
			k,
			front,
			group,
			"floor",
			side * width / 2,
			side * x0,
			side * x1,
			0,
			depth,
			26.96,
			27.92,
			FLOOR
		)
	end

	roof(k, lot, group, nil, nil, 72)
	for _, p in Shape.pieces(lot) do
		lamp(k, p.f, group, 0, 70.4, p.z0 + (p.z1 - p.z0) * 0.3)
		lamp(k, p.f, group, 0, 70.4, p.z0 + (p.z1 - p.z0) * 0.75)
	end

	-- The company's name over the run walls, on the avenue or the street.
	local signed = if outward then "in" else "out"
	for _, face in Shape.faces(lot) do
		if face.side == signed and face.i == 2 then
			local rgb = Look.companies[company].tube
			Signs.name(k, face.f, group, company, 0, 57, 1.2, rgb)
		end
	end
	tower(k, lot, group, 73, upOf(lot), seed)
end

-- V2 and S4: a hall two storeys high with a gallery, stairs along both ends, and a room on top.
local function hall(k: any, lot: any, tone: any, seed: number)
	local base = lot.id:gsub("t$", "")
	local v2 = base == "V2"
	local group = `{lot.id}{if v2 then "" else "_greybox"}/1`
	local pieces = Shape.pieces(lot)
	local n = #pieces
	local d0 = lot.r0
	local depth = if v2 then lot.r1 - lot.r0 else lot.l

	-- Floors. A piece without its end strips of 12.
	local function rest(i: number, p: any, za: number, zb: number, y0: number, y1: number)
		local trimPlus, trimMinus = i == 1, i == n
		if v2 == false then
			trimPlus, trimMinus = true, true
		end
		local function half(z: number): number
			return p.w0 + (p.w1 - p.w0) * (z - p.z0) / (p.z1 - p.z0)
		end
		for _, side in { -1, 1 } do
			local cut = if (side == 1 and trimPlus) or (side == -1 and trimMinus) then 12 else 0
			Shape.trap(
				k,
				p.f,
				group,
				"floor",
				0,
				side * (half(za) - cut),
				side * (half(zb) - cut),
				za,
				zb,
				y0,
				y1,
				FLOOR
			)
		end
	end
	-- The gallery: at the front of S4, where the bridge lands, and at the back of V2, away from the pad. V2's reaches
	-- past the foot of the upper stair, so that one walks onto it from the landing of the lower one.
	local ga, gb = if v2 then d0 + depth - 36 else d0 + 0.1, if v2 then d0 + depth - 0.1 else d0 + 20
	for i, p in pieces do
		rest(i, p, ga, gb, 41, 42)
		rest(i, p, d0 + 0.1, d0 + depth - 0.1, 55, 56)
		if ga > d0 + 1 then
			local w = p.w0 + (p.w1 - p.w0) * (ga - p.z0) / (p.z1 - p.z0)
			local cut0, cut1 = if i == 1 then 12 else 0, if i == n then 12 else 0
			Shape.box(
				k,
				p.f,
				group,
				"parapet",
				-w + cut1,
				42,
				ga,
				w - cut0,
				45.4,
				ga + 0.8,
				GOLD,
				{ material = "Metal" }
			)
		else
			local w = p.w0 + (p.w1 - p.w0) * (gb - p.z0) / (p.z1 - p.z0)
			Shape.box(
				k,
				p.f,
				group,
				"parapet",
				-w + 12,
				42,
				gb - 0.8,
				w - 12,
				45.4,
				gb,
				GOLD,
				{ material = "Metal" }
			)
		end
		for _, z in { 0.3, 0.75 } do
			lamp(k, p.f, group, 0, 55, d0 + depth * z)
			lamp(k, p.f, group, 0, 70.4, d0 + depth * z)
		end
		if n == 1 then
			for _, x in { -14, 14 } do
				Shape.box(k, p.f, group, "column", x - 2, 28, d0 + 30, x + 2, 55, d0 + 34, STONE)
				Shape.box(k, p.f, group, "column", x - 2, 56, d0 + 30, x + 2, 68, d0 + 34, STONE)
			end
		elseif i == 2 then
			Shape.box(k, p.f, group, "column", -2, 28, d0 + depth / 2, 2, 55, d0 + depth / 2 + 4, STONE)
			Shape.box(k, p.f, group, "column", -2, 56, d0 + depth / 2, 2, 68, d0 + depth / 2 + 4, STONE)
		end
	end
	-- The strips along the ends, with the stairs: 28 to 42 near the front, 42 to 56 near the back.
	local run = 24
	local low, high = d0 + 6, d0 + depth - 6 - run
	for _, face in Shape.ends(lot) do
		local x = face.x
		local function strip(a: number, b: number, z0: number, y: number)
			if b - a > 0.3 then
				local x0, x1 = x(a), x(b)
				Shape.box(
					k,
					face.f,
					group,
					"floor",
					math.min(x0, x1),
					y - 1,
					z0,
					math.max(x0, x1),
					y - 0.02,
					12.3,
					FLOOR
				)
			end
		end
		strip(d0 + 0.5, low, 2, 42)
		strip(low, low + run, 11.5, 42)
		strip(low + run, d0 + depth - 0.1, 2, 42)
		strip(d0 + 0.5, high, 2, 56)
		strip(high, high + run, 11.5, 56)
		strip(high + run, d0 + depth - 0.1, 2, 56)
		local out = face.f.XVector * face.sign
		for _, stair in { { low, 28 }, { high, 42 } } do
			local foot = face.f:PointToWorldSpace(V.new(x(stair[1]), stair[2], 7))
			Frame.stair(k, Shape.facing(foot, out), group, 14, run, 9, FLOOR)
		end
	end
	for _, p in within(lot) do
		Shape.slab(k, p, group, "roof", p.z0 + 0.1, p.z1 - 0.1, 71, 72.9, ROOF)
	end

	-- Fronts.
	for _, face in Shape.faces(lot) do
		if face.side == "end" then
			local x = (face :: any).x(d0 + depth / 2)
			shell(k, face.f, group, face.w, tone, {
				[28] = { kind = "solid", door = x },
				[42] = { kind = "glass" },
				[56] = { kind = "glass" },
			})
			continue
		end
		for m, part in split(face) do
			local what: { [number]: Storey } = {
				[28] = { kind = "glass" },
				[42] = { kind = "glass" },
				[56] = { kind = "glass" },
			}
			if v2 and face.side == "in" then
				if face.i < 3 then
					what[28], what[42] = { kind = "solid" }, { kind = "solid" }
				else
					what[28] = { kind = "glass", door = 0 }
				end
				if face.i == 1 then
					what[56] = { kind = "glass", door = 2 }
				end
			elseif v2 then
				what[28] = { kind = "solid" }
			elseif face.side == "in" then
				if m == 2 then
					what[28] = { kind = "glass", door = 0 }
				elseif m == 3 then
					what[42] = { kind = "glass", door = -4.6 }
				end
			else
				if m == 2 then
					what[28] = { kind = "glass", door = 0 }
				end
			end
			-- A hair behind the pad's face.
			local set = if v2 and face.side == "in" and face.i < 3 then 0.15 else 0
			shell(k, part.f * CF.new(0, 0, set), group, part.w, tone, what)
		end
	end

	-- The reception and the name over it, on the inside of the back wall.
	for _, face in Shape.faces(lot) do
		if face.side == "out" and face.i == (if v2 then 2 else 1) then
			local inside = face.f * CF.new(0, 0, 3) * CF.Angles(0, math.pi, 0)
			Shape.box(
				k,
				inside,
				group,
				"desk",
				-8,
				28,
				-9,
				8,
				31.4,
				-6.4,
				{ 112, 72, 46 },
				{ material = "Wood" }
			)
			Shape.box(k, inside, group, "desk top", -8.6, 31.4, -9.4, 8.6, 32, -6, STONE)
			local name, rgb = Signs.company(lot.id)
			Signs.name(k, inside, group, name, 0, 33, 1.1, rgb)
		end
	end
	if v2 then
		for _, face in Shape.faces(lot) do
			if face.side == "in" and face.i == 3 then
				local name, rgb = Signs.company(lot.id)
				Signs.name(k, face.f, group, name, 0, 58, 1.1, rgb)
			end
		end
	end
	tower(k, lot, group, 73, upOf(lot), seed)
end

function Lots.crossing(k: any, lot: any, seed: number)
	local tone = toned(upOf(lot).tone)
	local base = lot.id:gsub("t$", "")
	if base == "V1" or base == "S3" then
		headquarters(k, lot, tone, seed)
	else
		hall(k, lot, tone, seed)
	end
end

Lots.run = RUN

return Lots
