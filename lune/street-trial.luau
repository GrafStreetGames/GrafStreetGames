--!strict
-- The street kit's own trial: R1 and R2 of the ring with their street zone, a sample front of a closed lot across the
-- ring street, and dark figures to judge contrast. A scene of its own that never touches a match.
-- Usage: lune run street-trial, then lune run place street-trial.project.json
-- Everything above y 70 is a greybox here: the towers belong to the other kit. So are the rooms behind the plan's
-- openings (the real ones are the plaza's).
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Frame = require("../tools/sweep/frame")
local Ground = require("../tools/sweep/plaza/Ground")
local Headquarters = require("../tools/city/parts/Headquarters")
local Kit = require("../tools/city/kit")
local Layout = require("../tools/sweep/layout")
local Pad = require("../tools/sweep/parts/Pad")
local Street = require("../tools/sweep/street")
local Wall = require("../tools/sweep/street/Wall")

local V, CF = roblox.Vector3, roblox.CFrame

local LOW, MID, HIGH, ROOF = 28, 42, 56, 70
local COMPANY: { [string]: string } = { R1 = "ORVANE", R2 = "TESSUM" }

local model = roblox.Instance.new("Model") :: any
model.Name = "Trial"
local k: any = Kit.new("Street_greybox", model)

local used: { [string]: number } = {}
local function count(name: string, n: number)
	used[name] = (used[name] or 0) + n
end

Ground.build(k)

local lots: { [string]: any } = {}
for _, lot in Layout.lots("a") do
	lots[lot.id] = lot
end

local function half(lot: any, side: string): number
	return Frame.chord(if side == "in" then lot.r0 else lot.r1, lot.step) / 2
end

-- The front of piece i: the middle of its face and the face's width. End pieces reach to the end of the arc.
local function face(lot: any, i: number, side: string): (any, number)
	local w = half(lot, side)
	local w1 = Frame.chord(lot.r1, lot.step) / 2
	local x0, x1 = -w, w
	local e = (if i == 1 then 1 elseif i == lot.n then -1 else 0) * (if side == "in" then 1 else -1)
	if e == 1 then
		x1 = math.max(w, w1)
	elseif e == -1 then
		x0 = -math.max(w, w1)
	end
	return Frame.piece(lot, i, side, 0) * CF.new((x0 + x1) / 2, 0, 0), x1 - x0
end

-- The pad of a lot's side on this piece, in the face's frame.
local function padKeep(lot: any, i: number, side: string, frame: any): any
	for _, pad in Layout.pads("a") do
		if pad.on ~= lot.id then
			continue
		end
		local a, b = pad.points[1], pad.points[#pad.points]
		local outer = math.sqrt(a[1] * a[1] + a[2] * a[2]) > 200
		if outer ~= (side == "out") or (#pad.points == 2 and i ~= 3) or i == 1 or i == lot.n then
			continue
		end
		local p = frame:PointToObjectSpace(V.new(a[1], pad.y, a[2]))
		local q = frame:PointToObjectSpace(V.new(b[1], pad.y, b[2]))
		return {
			x0 = math.min(p.X, q.X),
			x1 = math.max(p.X, q.X),
			y0 = pad.y,
			y1 = pad.y + pad.high,
			kind = "pad",
		}
	end
	return nil
end

-- The openings of the plan on one face, as tools/sweep/plaza/Ring.luau has them.
local function keeps(lot: any, i: number, side: string, frame: any, width: number): { any }
	local list: { any } = {}
	local function keep(kind: string, x: number, wide: number, y0: number, y1: number)
		table.insert(list, { kind = kind, x0 = x - wide / 2, x1 = x + wide / 2, y0 = y0, y1 = y1 })
	end
	local ending = i == 1 or i == lot.n
	local pad = padKeep(lot, i, side, frame)
	local function window(y: number)
		keep("window", 0, math.min(14, width - 8), y, y + 8)
	end
	if ending then
		local s = if i == 1 then 1 else -1
		-- Positions are from the piece's middle; the face's middle is off it by the slant of the end.
		local middle = Frame.piece(lot, i, side, 0)
		local at = if side == "in" then -3 * s else s
		keep("door", frame:PointToObjectSpace(middle * V.new(at, 0, 0)).X, 10, LOW, LOW + 10)
		window(MID + 3)
		window(HIGH + 3)
	elseif side == lot.lobby then
		keep("lobby", 0, width, LOW, HIGH)
	else
		if pad then
			table.insert(list, pad)
		elseif i == 4 then
			keep("door", 0, 10, LOW, LOW + 10)
		end
		if not pad then
			if lot.id == "R2" and i == 2 then
				keep("bridge", 0, 10, MID, MID + 10)
			else
				window(MID + 3)
			end
		end
		if not pad or pad.y1 <= HIGH then
			window(HIGH + 3)
		end
	end
	return list
end

local function style(name: string): any
	local s = table.clone(Headquarters.styles[name]) :: any
	for _, key in { "wall", "upper", "floor", "stone" } do
		local c = s[key]
		s[key] = { math.floor(c[1] * 1.25 + 8), math.floor(c[2] * 1.25 + 8), math.floor(c[3] * 1.25 + 8) }
	end
	s.bright *= 1.3
	return s
end

-- The hall as the plaza builds it, without the word on its front: the canopy takes that band.
local function hall(lot: any)
	local company = COMPANY[lot.id]
	local mid = lot.a0 + lot.n * lot.step / 2
	local bow = -3.8
	local frame = Frame.at(lot.c, mid) * CF.new(0, 0, lot.r0 + bow)
	local options = {
		width = 75,
		depth = 70,
		storeys = 2,
		bow = bow,
		style = style(company),
		centrepiece = if company == "ORVANE" then "ring" else "stack",
		room = if company == "ORVANE" then "table" else "servers",
		pad = 0,
		slab = false,
	}
	Headquarters.lobby(k, frame * CF.new(0, LOW + 0.04, 0), options)
	Headquarters.floor(k, frame * CF.new(0, HIGH + 0.04, 0), options)
end

local function plain(group: string, frame: any, x0, x1, y0, y1, z0, z1, rgb: { number }, material: string?)
	Frame.put(k, frame, group)(
		"tower_greybox",
		x0,
		y0,
		z0,
		x1,
		y1,
		z1,
		rgb,
		{ material = material or "SmoothPlastic" }
	)
end

for n, id in { "R1", "R2" } do
	local lot = lots[id]
	hall(lot)
	for i = 1, lot.n do
		for _, side in { "in", "out" } do
			local frame, width = face(lot, i, side)
			local group = `{id}/{i}`
			local seed = n * 10 + i
			local list = keeps(lot, i, side, frame, width)
			local lobbySide = side == lot.lobby
			local parts = Street.front(k, frame, {
				group = group,
				width = width,
				seed = seed,
				use = if side == "in" then "plaza" else "street",
				company = COMPANY[id],
				floors = true,
				shell = not (lobbySide and i > 1 and i < lot.n),
				keep = list,
				-- Beside the hall's long canopy the end faces stay bare, or there would be no gap.
				canopy = if lobbySide then false else nil,
				mark = lobbySide and i == 3,
			})
			count(id, parts)
			-- A stand-in room behind every planned opening.
			local c = Wall.context(k, frame, `rooms/{id}{i}{side}`, width, seed)
			for j, keep in list do
				if keep.kind == "window" or keep.kind == "door" then
					Wall.interior(c, keep, seed + j)
				end
			end
		end
		-- Greybox mass above the street zone: a slab, a dark waist, a plain body.
		if lot.up then
			local middle = Frame.at(lot.c, lot.a0 + (i - 0.5) * lot.step) * CF.new(0, 0, lot.r0)
			local w = half(lot, "in")
			plain("towers", middle, -w, w, ROOF, ROOF + 1, 0, 76, { 40, 44, 54 })
			plain("towers", middle, -w, w, ROOF + 1, 84, 6, 70, { 40, 44, 54 })
			plain("towers", middle, -w, w, 84, if i == 3 then 210 else 180, 0, 76, { 84, 88, 100 })
		end
	end
	for which = 0, 1 do
		count(id, Street.head(k, lot, which))
	end
end

for _, pad in Layout.pads("a") do
	if pad.on == "R1" or pad.on == "R2" then
		Pad.build(k, pad)
	end
end

-- R1's twin, plain: the stand for the roof camera.
local twin = lots.R1t
for i = 1, twin.n do
	local middle = Frame.at(twin.c, twin.a0 + (i - 0.5) * twin.step) * CF.new(0, 0, twin.r0)
	local w = half(twin, "in")
	plain("twin", middle, -w, w, LOW, ROOF, 0, 76, { 84, 88, 100 })
	plain("twin", middle, -w, w, ROOF, ROOF + 3, -8, 76, { 40, 44, 54 })
end

-- A closed lot's front, across the ring street from R2: a sample, no lot of the plan stands at this line.
for i = 1, 4 do
	local degrees = 20 + (i - 0.5) * 8
	local frame = Frame.at(nil, degrees) * CF.new(0, 0, 264)
	local wide = Frame.chord(264, 8)
	count(
		"sample",
		Street.front(k, frame, {
			group = `sample/{i}`,
			width = wide,
			seed = i,
			use = "street",
			company = "CALDUS",
		})
	)
	plain("sample body", frame, -wide / 2, wide / 2, LOW, ROOF, 9, 16, { 84, 88, 100 })
	plain("sample body", frame, -wide / 2, wide / 2, ROOF, ROOF + 1, 0, 16, { 40, 44, 54 })
end

-- Figures in dark clothes, 1.5 out from a wall.
local function figure(frame: any, x: number)
	local dark, darker = { 34, 36, 44 }, { 22, 24, 30 }
	local function box(x0, x1, y0, y1, z0, z1, rgb)
		Frame.put(k, frame, "figures")(
			"figure",
			x + x0,
			LOW + y0,
			z0,
			x + x1,
			LOW + y1,
			z1,
			rgb,
			{ material = "Fabric", solid = false }
		)
	end
	box(-1, -0.1, 0, 2, -2, -1.1, darker)
	box(0.1, 1, 0, 2, -2, -1.1, darker)
	box(-1, 1, 2, 4, -2.05, -1.05, dark)
	box(-1.9, -1.05, 2, 4, -2, -1.1, dark)
	box(1.05, 1.9, 2, 4, -2, -1.1, dark)
	box(-0.65, 0.65, 4, 5.3, -2.2, -0.9, darker)
end
-- R1's and R2's end faces on the plaza (sun), and on the ring street (shade).
for _, id in { "R1", "R2" } do
	for _, side in { "in", "out" } do
		local lot = lots[id]
		local i = if side == "in" then lot.n else 1
		local frame = face(lot, i, side)
		figure(frame, -9)
	end
end

if not fs.isDir("build") then
	fs.writeDir("build")
end
fs.writeFile("build/street-trial.rbxm", roblox.serializeModel({ model }))

local total = 0
for _, item in model:GetDescendants() do
	if item:IsA("BasePart") then
		total += 1
	end
end
print(
	`street kit parts: R1 {used.R1}, R2 {used.R2}, closed sample of 4 faces {used.sample}; whole trial {total}`
)
