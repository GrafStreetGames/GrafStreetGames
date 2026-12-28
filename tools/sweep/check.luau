--!strict
-- The contracts of the curved city, measured on the baked models. Works along each part's own faces, so turned pads
-- and walls count like straight ones. Used by lune run sweep-check and by the bake.
local r = require("@lune/roblox")

local Budget = require("./budget")
local Geometry = require("../city/geometry")
local Layout = require("./layout")
local Views = require("./views")

local V, CF = r.Vector3, r.CFrame

local Check = {}

local CELL = 32

export type Index = { [number]: { any } }

local function key(i: number, j: number): number
	return i * 4096 + j
end

-- The slanted face of a wedge, out of the solid. A wedge's slope runs from its low front to its high back edge.
local function slope(part: any): any
	if part.ClassName ~= "WedgePart" then
		return nil
	end
	local size = part.Size
	return part.CFrame:VectorToWorldSpace(V.new(0, size.Z, -size.Y).Unit)
end

-- Like Geometry.overlaps, but a wedge is only the half of its box under the slope.
local function overlaps(probe: any, s: any): boolean
	if not Geometry.overlaps(probe, s) then
		return false
	end
	local n = slope(s.part)
	if not n then
		return true
	end
	local span = 0
	for i = 1, 3 do
		span += math.abs(probe.axes[i]:Dot(n)) * probe.half[i]
	end
	return (probe.at - s.at):Dot(n) - span < -0.01
end

-- Solids by where they are on the ground, so that a test only looks at its neighbours.
function Check.index(solids: { any }): Index
	local index: Index = {}
	for _, s in solids do
		for i = math.floor((s.at.X - s.reach.X) / CELL), math.floor((s.at.X + s.reach.X) / CELL) do
			for j = math.floor((s.at.Z - s.reach.Z) / CELL), math.floor((s.at.Z + s.reach.Z) / CELL) do
				local list = index[key(i, j)]
				if not list then
					list = {}
					index[key(i, j)] = list
				end
				table.insert(list, s)
			end
		end
	end
	return index
end

local function near(index: Index, x0: number, z0: number, x1: number, z1: number, fn: (any) -> boolean): any
	for i = math.floor(x0 / CELL), math.floor(x1 / CELL) do
		for j = math.floor(z0 / CELL), math.floor(z1 / CELL) do
			for _, s in index[key(i, j)] or {} do
				if fn(s) then
					return s
				end
			end
		end
	end
	return nil
end

function Check.hits(index: Index, probe: any, skip: ((any) -> boolean)?): any
	local at, reach = probe.at, probe.reach
	return near(index, at.X - reach.X, at.Z - reach.Z, at.X + reach.X, at.Z + reach.Z, function(s)
		return not (skip and skip(s.part)) and overlaps(probe, s)
	end)
end

-- The face of a thin upright part that has a Front attribute: its middle frame (LookVector out), width, height, depth.
function Check.face(part: any): (any, number, number, number)
	local front = part:GetAttribute("Front")
	local cf, size = part.CFrame, part.Size
	local right = V.new(0, 1, 0):Cross(front).Unit
	local function extent(axis: any): number
		return math.abs(cf.RightVector:Dot(axis)) * size.X
			+ math.abs(cf.UpVector:Dot(axis)) * size.Y
			+ math.abs(cf.LookVector:Dot(axis)) * size.Z
	end
	local thick = extent(front)
	local at = cf.Position + front * (thick / 2)
	return CF.lookAlong(at, front), extent(right), extent(V.new(0, 1, 0)), thick
end

local function box(at: any, width: number, height: number, depth: number): any
	return Geometry.solid({ CFrame = at, Size = V.new(width, height, depth) })
end

-- The box in front of a face, from `from` to `to` studs out.
function Check.front(part: any, from: number, to: number): any
	local face, width, height = Check.face(part)
	return box(face * CF.new(0, 0, -(from + to) / 2), math.max(0.1, width - 0.4), height - 0.4, to - from)
end

function Check.clearDepth(index: Index, part: any, most: number): number
	local free = 0
	while free < most do
		if
			Check.hits(index, Check.front(part, free + 0.05, free + 1), function(other)
				return other == part
			end)
		then
			return free
		end
		free += 1
	end
	return most
end

-- How many spots of the face have nothing solid behind them. Other pad pieces do not count.
function Check.backed(index: Index, part: any, step: number): number
	local face, width, height, thick = Check.face(part)
	local holes = 0
	for u = -width / 2 + 0.6, width / 2 - 0.6, step do
		for v = -height / 2 + 0.6, height / 2 - 0.6, step do
			local probe = box(face * CF.new(u, v, thick + 0.4), 0.2, 0.2, 0.2)
			if
				not Check.hits(index, probe, function(other)
					return other:HasTag("PortalSurface") or other:HasTag("BreakablePane")
				end)
			then
				holes += 1
			end
		end
	end
	return holes
end

-- Does the straight line from a to b meet nothing that blocks the view?
function Check.sees(index: Index, a: any, b: any): boolean
	local way = b - a
	local long = way.Magnitude
	local n = math.ceil(long / CELL * 2)
	for i = 0, n - 1 do
		local p, q = a + way * (i / n), a + way * ((i + 1) / n)
		local found = near(
			index,
			math.min(p.X, q.X),
			math.min(p.Z, q.Z),
			math.max(p.X, q.X),
			math.max(p.Z, q.Z),
			function(s)
				if s.part.Transparency >= 0.5 then
					return false
				end
				-- Slabs: where does the line enter and leave the box, along the box's own axes.
				local from, to = 0, 1
				local d = a - s.at
				for axis = 1, 3 do
					local o, v, h = d:Dot(s.axes[axis]), way:Dot(s.axes[axis]), s.half[axis]
					if math.abs(v) < 1e-9 then
						if math.abs(o) > h then
							return false
						end
					else
						local t0, t1 = (-h - o) / v, (h - o) / v
						from, to = math.max(from, math.min(t0, t1)), math.min(to, math.max(t0, t1))
					end
				end
				local n = slope(s.part)
				if n and from < to then
					-- Only the part of the line under the slope counts.
					local o, v = d:Dot(n), way:Dot(n)
					if math.abs(v) < 1e-9 then
						return o < 0
					elseif v > 0 then
						to = math.min(to, -o / v)
					else
						from = math.max(from, -o / v)
					end
				end
				return from < to
			end
		)
		if found then
			return false
		end
	end
	return true
end

local function at(part: any): string
	local p = part.CFrame.Position
	return `{part.Name} at {math.round(p.X)}, {math.round(p.Y)}, {math.round(p.Z)}`
end

-- `models`: one per team, named after it. Returns what is wrong, and notes that are not failures.
function Check.run(models: { any }): ({ string }, { string })
	local failures: { string }, notes: { string } = {}, {}
	local function fail(why: string)
		table.insert(failures, why)
	end

	local solids, pads, runs, spawns = {}, {}, {}, {}
	local total = 0
	for _, model in models do
		local count, outside, zone = 0, 0, 0
		for _, part in model:GetDescendants() do
			if not part:IsA("BasePart") then
				continue
			end
			count += 1
			if part.CanCollide then
				table.insert(solids, Geometry.solid(part))
			end
			if part:HasTag("PortalSurface") and part:GetAttribute("Moving") == false then
				local name = part:GetAttribute("Pad")
				pads[name] = pads[name] or {}
				table.insert(pads[name], part)
			elseif part:HasTag("WallRun") then
				table.insert(runs, part)
			elseif part:IsA("SpawnLocation") then
				table.insert(spawns, part)
			end
			local p = part.CFrame.Position
			local far = math.sqrt(p.X * p.X + p.Z * p.Z)
			if model.Name ~= "Points" and part.CanCollide and far > Layout.edge + 8 then
				outside += 1
			end
			-- Each team builds in its own ring. The reused under layer and the loop shuttle are team a's.
			if
				(model.Name == "Plaza" and far > 318)
				or (model.Name == "Avenue" and far < 236)
				or (model.Name == "Points" and far < 264)
			then
				zone += 1
			end
		end
		total += count
		local most = (Budget :: any)[model.Name]
		if most and count > most then
			fail(`{model.Name} has {count} parts, its budget is {most}`)
		end
		if outside > 0 then
			fail(`{model.Name}: {outside} solid parts outside the edge`)
		end
		if zone > 0 then
			fail(`{model.Name}: {zone} parts outside its zone`)
		end
		table.insert(notes, `{model.Name}: {count} parts`)
	end
	if total > Budget.Total then
		fail(`{total} parts in all, the most is {Budget.Total}`)
	end
	local index = Check.index(solids)

	for _, lot in Layout.lots() do
		if lot.kind == "arc" and lot.step > 10 then
			fail(`{lot.id} turns {lot.step} degrees per piece`)
		end
	end

	-- Portal pads.
	local count = 0
	for name, pieces in pads do
		count += 1
		table.sort(pieces, function(a, b)
			return a:GetAttribute("Piece") < b:GetAttribute("Piece")
		end)
		for i, part in pieces do
			for _, attribute in
				{ "Front", "Width", "Height", "ClearDepth", "Pad", "Piece", "Pair", "Moving", "Level" }
			do
				if part:GetAttribute(attribute) == nil then
					fail(`pad {name}: no {attribute}`)
				end
			end
			local face, width, height = Check.face(part)
			if width < 14 - 0.05 then
				fail(`pad {name} piece {i}: only {math.round(width * 10) / 10} wide`)
			end
			if Check.clearDepth(index, part, 6) < 6 then
				fail(`pad {name} piece {i} ({at(part)}): less than 6 clear in front`)
			end
			local holes = Check.backed(index, part, 2)
			if holes > 0 then
				fail(`pad {name} piece {i} ({at(part)}): {holes} spots with nothing behind`)
			end
			local next = pieces[i + 1]
			if next then
				local other, wide = Check.face(next)
				local gap = (face * V.new(width / 2, -height / 2, 0) - other * V.new(
					-wide / 2,
					-height / 2,
					0
				)).Magnitude
				-- The face's RightVector points to the left seen from the front.
				local joint = (face * V.new(-width / 2, -height / 2, 0) - other * V.new(
					wide / 2,
					-height / 2,
					0
				)).Magnitude
				if math.min(gap, joint) > 0.3 then
					fail(
						`pad {name}: pieces {i} and {i + 1} are {math.round(math.min(gap, joint) * 10) / 10} apart`
					)
				end
				local turn = math.deg(math.acos(math.clamp(face.LookVector:Dot(other.LookVector), -1, 1)))
				if turn > 10.05 then
					fail(`pad {name}: {math.round(turn)} degrees at joint {i}`)
				end
			end
		end
	end
	if count ~= #Layout.padData * 2 then
		fail(`{count} pads, the plan has {#Layout.padData * 2}`)
	end

	-- Run walls: 4 clear in front, something solid behind.
	for _, part in runs do
		local face, width, height = Check.face(part)
		local front = box(face * CF.new(0, 0.3, -2.15), width - 2, height - 1, 3.7)
		if Check.hits(index, front) then
			fail(`{at(part)}: a run wall with less than 4 clear in front`)
		end
		if Check.backed(index, part, 4) > width * height / 16 * 0.2 then
			fail(`{at(part)}: a run wall with nothing behind`)
		end
	end

	-- Spawns, and that nobody outside a base or on a pad sees one.
	if #spawns ~= 30 then
		fail(`{#spawns} spawns, not 30`)
	end
	local function floored(p: any): boolean
		return Check.hits(index, box(CF.new(p.X, p.Y - 1, p.Z), 1, 2, 1)) ~= nil
	end
	for _, spawn in spawns do
		if not floored(spawn.CFrame.Position - V.new(0, 0.5, 0)) then
			fail(`{at(spawn)}: nothing under it`)
		end
	end
	for _, mark in Layout.marks do
		if not floored(V.new(mark.at[1], mark.at[2], mark.at[3])) then
			fail(`point {mark.name}: nothing under it`)
		end
	end
	local eyes = {}
	for half = 1, 2 do
		local turn = Layout.half(half)
		for _, x in { -90, -40, -6, 0, 6, 40, 90 } do
			for _, z in { -546, -520, -470 } do
				table.insert(eyes, turn * V.new(x, 33, z))
			end
		end
		for _, x in { -110, -80, -74, 74, 80, 110 } do
			for _, z in { -640, -600, -570, -565, -560, -540 } do
				table.insert(eyes, turn * V.new(x, 33, z))
			end
		end
	end
	for _, pieces in pads do
		for _, part in pieces do
			local face = Check.face(part)
			table.insert(eyes, face * V.new(0, 0, -1))
		end
	end
	local seen = 0
	local example: string? = nil
	for _, eye in eyes do
		for _, spawn in spawns do
			local head = spawn.CFrame.Position + V.new(0, 4, 0)
			if (eye - head).Magnitude < 400 and Check.sees(index, eye, head) then
				seen += 1
				example = example
					or `{at(spawn)} from {math.round(eye.X)}, {math.round(eye.Y)}, {math.round(eye.Z)}`
				break
			end
		end
	end
	if seen > 0 then
		fail(`{seen} places outside see a spawn pad, for example {example}`)
	end

	-- Falls: inside the edge there is always something to land on.
	local holes, first = 0, nil
	for x = -644, 644, 7 do
		for z = -644, 644, 7 do
			if x * x + z * z < 644 * 644 and not Check.hits(index, box(CF.new(x, -15, z), 1, 90, 1)) then
				holes += 1
				first = first or `{x}, {z}`
			end
		end
	end
	if holes > 0 then
		fail(`{holes} spots to fall out of the map, for example {first}`)
	end

	-- Long views from the open promenade, at eye height. The plaza itself is 330 from front to front, so a line into a
	-- hall across it may be a little over 300; nothing may see further than 360.
	local longest, over = 0, 0
	local spots = Views.sample(Views.field(models, 32.5), 104, 163, 16.5, 1)
	local worst: Views.Sight? = nil
	for _, sight in spots do
		if sight.length > 300 then
			over += 1
		end
		if sight.length > longest then
			longest, worst = sight.length, sight
		end
	end
	if longest > 360 and worst then
		fail(
			`a view of {math.round(longest)} from the promenade at {math.round(worst.x)}, {math.round(worst.z)} towards {worst.degrees} degrees, the most is 360`
		)
	end
	if over > #spots * 0.25 then
		fail(`{over} of {#spots} promenade spots see over 300, the most is a quarter`)
	end
	-- The outer streets, the same way at one spot every 16 studs.
	local far, farthest = 0, nil :: Views.Sight?
	for _, sight in Views.sample(Views.field(models, 32.5), 244, 640, 16, 2) do
		if sight.length > far then
			far, farthest = sight.length, sight
		end
	end
	if far > 370 and farthest then
		fail(
			`a view of {math.round(far)} on the outer streets at {math.round(farthest.x)}, {math.round(
				farthest.z
			)} towards {farthest.degrees} degrees, the most is 370`
		)
	end
	table.insert(notes, `outer streets: longest view {math.round(far)}`)
	table.insert(
		notes,
		`promenade: longest view {math.round(longest)}, {over} of {#spots} spots see over 300`
	)

	table.insert(notes, `{total} parts, {count} pads, {#runs} run walls, {#spawns} spawns`)
	return failures, notes
end

return Check
