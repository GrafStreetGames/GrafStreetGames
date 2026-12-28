--!strict
-- A walk over the baked curved city, without Studio: from the north spawn, over every surface a body can walk to
-- (no jumps, no wall runs). Prints which places were reached and where one can walk off into nothing.
-- Usage: lune run tools/sweep/measure/walk
local fs = require("@lune/fs")
local r = require("@lune/roblox")

local Check = require("../check")
local Geometry = require("../../city/geometry")
local Layout = require("../layout")

local V = r.Vector3
local STEP, UP, BODY, CELL = 2, 2.4, 5, 8

local columns: { [string]: { any } } = {}
for _, name in { "Plaza", "Avenue", "Points" } do
	local model = r.deserializeModel(fs.readFile(`assets/maps/sweep/{name}.rbxm`))[1]
	for _, s in
		Geometry.collect(model, function(p)
			return p.CanCollide
		end)
	do
		-- A pane thinner than the grid would slip between two columns: widen it for this walk.
		for i, a in s.axes do
			if math.abs(a.Y) < 0.5 then
				s.half[i] = math.max(s.half[i], 0.55)
			end
		end
		for i = math.floor((s.at.X - s.reach.X) / CELL), math.floor((s.at.X + s.reach.X) / CELL) do
			for j = math.floor((s.at.Z - s.reach.Z) / CELL), math.floor((s.at.Z + s.reach.Z) / CELL) do
				local key = `{i},{j}`
				columns[key] = columns[key] or {}
				table.insert(columns[key], s)
			end
		end
	end
end

-- The solid spans of the vertical line at (x, z), merged, low to high.
local seen: { [string]: { { number } } } = {}
local function spans(x: number, z: number): { { number } }
	local id = `{x},{z}`
	local found = seen[id]
	if found then
		return found
	end
	local list = {}
	for _, s in columns[`{math.floor(x / CELL)},{math.floor(z / CELL)}`] or {} do
		local from, to = -1e9, 1e9
		local dx, dz = x - s.at.X, z - s.at.Z
		for i, a in s.axes do
			local o, d, h = a.X * dx + a.Z * dz, a.Y, s.half[i]
			if math.abs(d) < 1e-6 then
				if math.abs(o) > h then
					to = -1e9
				end
			else
				local t0, t1 = (-h - o) / d, (h - o) / d
				from, to = math.max(from, math.min(t0, t1)), math.min(to, math.max(t0, t1))
			end
		end
		if s.part.ClassName == "WedgePart" and to > from then
			local size = s.part.Size
			local n = s.part.CFrame:VectorToWorldSpace(V.new(0, size.Z, -size.Y).Unit)
			local o = n.X * dx + n.Z * dz
			if math.abs(n.Y) < 1e-6 then
				if o > 0 then
					to = -1e9
				end
			elseif n.Y > 0 then
				to = math.min(to, -o / n.Y)
			else
				from = math.max(from, -o / n.Y)
			end
		end
		if to - from > 0.001 then
			table.insert(list, { s.at.Y + from, s.at.Y + to })
		end
	end
	table.sort(list, function(a, b)
		return a[1] < b[1]
	end)
	local merged: { { number } } = {}
	for _, span in list do
		local last = merged[#merged]
		if last and span[1] <= last[2] + 0.05 then
			last[2] = math.max(last[2], span[2])
		else
			table.insert(merged, { span[1], span[2] })
		end
	end
	seen[id] = merged
	return merged
end

local function free(x: number, z: number, low: number, high: number): boolean
	for _, span in spans(x, z) do
		if span[1] < high and span[2] > low then
			return false
		end
	end
	return true
end

-- Heights a body can stand at, on this column.
local function floors(x: number, z: number): { number }
	local list = {}
	local all = spans(x, z)
	for i, span in all do
		local above = all[i + 1]
		if not above or above[1] - span[2] >= BODY then
			table.insert(list, span[2])
		end
	end
	return list
end

local reached: { [string]: { number } } = {}
local queue: { { number } } = {}
local function visit(x: number, z: number, y: number)
	local id = `{x},{z}`
	reached[id] = reached[id] or {}
	for _, other in reached[id] do
		if math.abs(other - y) < 0.5 then
			return
		end
	end
	table.insert(reached[id], y)
	table.insert(queue, { x, z, y })
end

local function even(n: number): number
	return math.floor(n / STEP + 0.5) * STEP
end

visit(0, -606, 28) -- the north spawn pads, see SweepMatch
local voids: { { number } } = {}
local head = 0
while head < #queue do
	head += 1
	local x, z, y = queue[head][1], queue[head][2], queue[head][3]
	for _, d in { { STEP, 0 }, { -STEP, 0 }, { 0, STEP }, { 0, -STEP } } do
		local nx, nz = x + d[1], z + d[2]
		if nx * nx + nz * nz > 648 * 648 then
			continue
		end
		local mx, mz = x + d[1] / 2, z + d[2] / 2
		-- Nothing in the way of the body between the two spots.
		if not free(mx, mz, y + UP, y + BODY) then
			continue
		end
		local best: number? = nil
		for _, top in floors(nx, nz) do
			if top <= y + UP and (not best or top > best) then
				best = top
			end
		end
		if best then
			if free(nx, nz, math.max(best, y) + 0.05, math.max(best, y) + BODY - 0.05) or best > y then
				visit(nx, nz, best)
			end
		else
			-- Nothing at all under the feet: a fall out of the map.
			local all = spans(nx, nz)
			if #all == 0 or all[1][1] > y + UP then
				table.insert(voids, { nx, y, nz })
			end
		end
	end
end
print(`walked {#queue} spots`)

local function at(name: string, x: number, y: number, z: number, radius: number)
	local n = 0
	for dx = -radius, radius, STEP do
		for dz = -radius, radius, STEP do
			for _, h in reached[`{even(x) + dx},{even(z) + dz}`] or {} do
				if math.abs(h - y) < 2 then
					n += 1
				end
			end
		end
	end
	print(`{if n > 0 then "reached" else "NOT REACHED"} {name} ({n})`)
end

for _, zone in Layout.marks do
	at(`point {zone.name}`, zone.at[1], zone.at[2], zone.at[3], 16)
end
at("south base", 0, 28, 604, 20)
for _, lot in Layout.lots() do
	if lot.lobby then
		local mid = lot.a0 + lot.n * lot.step / 2
		local radius = if lot.lobby == "out" then lot.r1 - 30 else lot.r0 + 30
		local frame = require("../frame").at(lot.c, mid) * r.CFrame.new(0, 0, radius)
		local p = frame.Position
		for _, y in { 28, 42, 56 } do
			-- V2's hall is open two storeys high: its gallery is along the back only.
			if y == 42 and lot.id:sub(1, 2) == "V2" then
				p = (require("../frame").at(lot.c, mid) * r.CFrame.new(0, 0, lot.r1 - 14)).Position
			elseif y == 56 then
				p = frame.Position
			end
			at(`hall {lot.id}{if lot.half == 2 then " south" else ""} floor {y}`, p.X, y, p.Z, 20)
		end
	end
end

-- Where one can walk off into nothing, gathered into 24-stud squares.
local squares: { [string]: number } = {}
for _, v in voids do
	local id = `x {math.floor(v[1] / 24) * 24} y {math.floor(v[2] + 0.5)} z {math.floor(v[3] / 24) * 24}`
	squares[id] = (squares[id] or 0) + 1
end
local list = {}
for id, n in squares do
	table.insert(list, { id, n })
end
table.sort(list, function(a, b)
	return a[2] > b[2]
end)
print(`{#voids} edges over nothing, in {#list} squares`)
for i = 1, math.min(30, #list) do
	print(`  {list[i][1]}: {list[i][2]}`)
end
