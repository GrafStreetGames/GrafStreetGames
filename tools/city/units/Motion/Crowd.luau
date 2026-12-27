--!strict
-- Where the people are: strolling along shop fronts and round the terraces, talking by the doors, looking into windows,
-- sitting on benches and drinking at counters. Never in the open ground between the bases, the stairs, the gates and the
-- objectives: every lane and spot is checked here against the finished map. They flee into the doors (see Walkers).
local Gatherings = require("./Gatherings")
local Kit = require("../../kit")
local Layout = require("../../layout")
local Person = require("./Person")
local Site = require("./Site")

local UP, TERRACE = Layout.UP, Layout.TERRACE
local WALKERS, TALKS, LOOKERS, SITTERS, DRINKERS = 46, 12, 10, 12, 6

return function(k: Kit.Kit, site: Site.Site)
	local CF, V = k.CF, k.V
	local sqrt, floor, abs = math.sqrt, math.floor, math.abs

	-- Out of every way that is fought over.
	local function allowed(x: number, z: number): boolean
		if Layout.gateZone(x, z, 8) or Layout.court(x, z) < 38 or Layout.rift(x, z) then
			return false
		end
		if abs(x) < 76 and abs(z) > 352 then
			return false
		end
		for _, s in Layout.stairs do
			local b = s.box
			local ex, ez = abs(s.way[1]) * 16 + 7, abs(s.way[2]) * 16 + 7
			if x > b[1] - ex and x < b[3] + ex and z > b[2] - ez and z < b[4] + ez then
				return false
			end
		end
		return true
	end
	local function free(x: number, y: number, z: number): boolean
		return allowed(x, z) and site.standable(x, y, z)
	end
	-- Walking straight from a to b, a narrow body.
	local function open(a: any, b: any): boolean
		local d = b - a
		for i = 0, math.floor(d.Magnitude) do
			local p = a + d * (i / math.max(1, math.floor(d.Magnitude)))
			if site.hits(p.X, p.Z, a.Y + 0.45, a.Y + 4.5, 0.4) then
				return false
			end
		end
		return true
	end

	-- The shop doors of the upper city, each with the way out of it, grouped by the face of the building.
	type Door = { at: any, out: any }
	local faces: { { out: any, plane: number, doors: { Door } } } = {}
	local doors: { Door } = {}
	local ways = {}
	for _, item in k.unit.Parent.Upper:GetDescendants() do
		if item:IsA("BasePart") and (item.Name == "doorway" or item.Name == "door") then
			table.insert(ways, item)
		end
	end
	-- A shop with a dark way in has an open leaf beside it too: the way in counts.
	table.sort(ways, function(a, b)
		return a.Name == "doorway" and b.Name ~= "doorway"
	end)
	for _, item in ways do
		local at = item.CFrame.Position
		if abs(at.Y - UP - 4) > 1.5 then
			continue
		end
		local seen = false
		for _, door in doors do
			seen = seen or (door.at - V.new(at.X, UP, at.Z)).Magnitude < 4.5
		end
		if seen then
			continue
		end
		local normal = if item.Size.X < item.Size.Z then V.new(1, 0, 0) else V.new(0, 0, 1)
		for _, s in { 1, -1 } do
			local out = normal * s
			local spot = V.new(item.CFrame.Position.X, UP, item.CFrame.Position.Z)
			if free(spot.X + out.X * 3.2, UP, spot.Z + out.Z * 3.2) then
				local door = { at = spot + out * 0.4, out = out }
				table.insert(doors, door)
				local plane = spot:Dot(normal)
				local home = nil
				for _, face in faces do
					if face.out:Dot(out) > 0.9 and abs(face.plane - plane) < 1.5 then
						home = face
						break
					end
				end
				if not home then
					home = { out = out, plane = plane, doors = {} }
					table.insert(faces, home)
				end
				table.insert(home.doors, door)
				break
			end
		end
	end

	local function near(p: any): { Door }
		local list = {}
		for _, door in doors do
			if (door.at - p).Magnitude < 60 then
				table.insert(list, door)
			end
		end
		return list
	end
	local number, doorless = 0, 0
	local function add(values: { [string]: any }, pose: any, p: Person.Pose?, near: { Door })
		number += 1
		-- Up to four doors this one can run to in a straight line.
		local list = table.clone(near)
		local from = pose.Position
		-- One who sits gets up to the front of the bench first.
		local start = if p and p.sit then from + pose.LookVector * 2.6 else from
		table.sort(list, function(a, b)
			return (a.at - from).Magnitude < (b.at - from).Magnitude
		end)
		local found = 0
		for _, door in list do
			if found >= 4 or (door.at - from).Magnitude > 60 then
				break
			end
			if abs(door.at.Y - from.Y) < 1 and open(start, door.at + door.out * 1.2) then
				found += 1
				values["Door" .. found] = door.at
			end
		end
		if found == 0 then
			doorless += 1
		end
		values.Pivot = pose
		local where = k.walker(values)
		local model = k.unit.Walkers:GetChildren()
		local size = Person.build(k, where, pose, number, p)
		model[#model]:SetAttribute("Size", size)
		if p and p.sit then
			model[#model]:SetAttribute("Sit", true)
		end
		if (p and p.hold) or Person.carries(number) then
			model[#model]:SetAttribute("Hold", true)
		end
	end

	-- Stretches of free ground beside a line: at(s) is the middle of the lane, across the sideways unit there.
	local function stretches(from: number, to: number, spot: (number) -> (any, any)): { { number } }
		local found, start = {}, nil
		local s = from
		while s <= to + 2 do
			local ok = s <= to
			if ok then
				local p, across = spot(s)
				for _, d in { -1, 0, 1 } do
					local q = p + across * d
					ok = ok and free(q.X, q.Y, q.Z)
				end
			end
			if ok then
				start = start or s
			elseif start then
				if s - 4 - start >= 15 then -- the rounded ends reach a stud past the run
					table.insert(found, { start + 1, s - 3 })
				end
				start = nil
			end
			s += 2
		end
		return found
	end

	-- Lanes: along the shop fronts, 3.6 studs out.
	type Lane = { long: number, make: (number, number) -> () }
	local lanes: { Lane } = {}
	-- The middle lines of the straight lanes: nobody stays where the strollers pass.
	local walked: { { a: any, b: any } } = {}
	local OUT, WIDTH = 3.6, 2
	for _, face in faces do
		local along = V.new(abs(face.out.Z), 0, abs(face.out.X))
		local first, last = math.huge, -math.huge
		for _, door in face.doors do
			first = math.min(first, door.at:Dot(along))
			last = math.max(last, door.at:Dot(along))
		end
		local base = face.doors[1].at - along * face.doors[1].at:Dot(along) + face.out * (OUT - 0.4)
		for _, run in
			stretches(first - 30, last + 30, function(s)
				return base + along * s, face.out
			end)
		do
			local a, b = base + along * run[1], base + along * run[2]
			table.insert(walked, { a = a, b = b })
			table.insert(lanes, {
				long = run[2] - run[1],
				make = function(share: number, speed: number)
					local around = 2 * (b - a).Magnitude + math.pi * WIDTH
					local start = a:Lerp(b, share) + face.out * (WIDTH / 2)
					add({
						A = a,
						B = b,
						Width = WIDTH,
						At = share * (b - a).Magnitude,
						Speed = speed,
						Phase = share * around / speed,
						Shop = -face.out,
					}, CF.lookAlong(start, along), nil, face.doors)
				end,
			})
		end
	end
	-- And round the raised terraces.
	for _, run in
		stretches(0, 360 * math.pi / 180 * 122, function(s)
			local a = s / 122
			local out = V.new(math.cos(a), 0, math.sin(a))
			return V.new(0, TERRACE, 0) + out * 122, out
		end)
	do
		local r = 122
		table.insert(lanes, {
			long = run[2] - run[1],
			make = function(share: number, speed: number)
				local a = (run[1] + (run[2] - run[1]) * share) / r
				local out = V.new(math.cos(a), 0, math.sin(a))
				local way = V.new(-out.Z, 0, out.X)
				add({
					Middle = V.new(0, TERRACE, 0),
					Radius = r,
					From = run[1] / r,
					To = run[2] / r,
					Width = WIDTH,
					At = share * (run[2] - run[1]),
					Speed = speed,
					Phase = share * 2 * (run[2] - run[1]) / speed,
				}, CF.lookAlong(V.new(0, TERRACE, 0) + out * (r + 1), way), nil, {})
			end,
		})
	end
	table.sort(lanes, function(a, b)
		return a.long > b.long
	end)
	-- Every lane gets one walker, the long ones more, until the number is reached.
	local counts, left = {}, WALKERS
	local round = 0
	while left > 0 and round < 4 do
		round += 1
		for i, lane in lanes do
			if left > 0 and lane.long > (round - 1) * 24 then
				counts[i] = (counts[i] or 0) + 1
				left -= 1
			end
		end
	end
	for i, lane in lanes do
		for n = 1, counts[i] or 0 do
			-- One pace in one lane, so that nobody walks through another.
			lane.make((n - 0.6) / counts[i], 2.6 + i % 4 * 0.35)
		end
	end

	-- Those who stay. Doors are taken in a scattered order, so that they spread over the whole city.
	local order = table.clone(doors)
	for i = #order, 2, -1 do
		local j = floor(abs(math.sin(i * 12.9898) * 43758.5453) % 1 * i) + 1
		order[i], order[j] = order[j], order[i]
	end
	local taken: { any } = {}
	local function spare(p: any, gap: number, off: number?): boolean
		for _, q in taken do
			if (p - q).Magnitude < gap then
				return false
			end
		end
		for _, lane in walked do
			local way = lane.b - lane.a
			local t = math.clamp((p - lane.a):Dot(way) / way:Dot(way), 0, 1)
			local d = p - lane.a - way * t
			if abs(d.Y) < 3 and V.new(d.X, 0, d.Z).Magnitude < WIDTH / 2 + (off or 1.4) then
				return false
			end
		end
		return true
	end

	-- On the benches round the trees and beds.
	local sat = 0
	for _, item in k.unit.Parent.Upper:GetDescendants() do
		if sat >= SITTERS then
			break
		end
		if not item:IsA("BasePart") or (item.Name ~= "seat" and item.Name ~= "bed seat") then
			continue
		end
		local y = item.CFrame.Position.Y + item.Size.Y / 2 - 2
		local size, cf = item.Size, item.CFrame
		for _, way in { cf.LookVector, -cf.LookVector, cf.RightVector, -cf.RightVector } do
			-- Only across the short side of a long bench.
			local deep = abs(way:Dot(cf.RightVector)) * size.X + abs(way:Dot(cf.LookVector)) * size.Z
			local wide = size.X + size.Z - deep
			if deep > wide + 1 then
				continue
			end
			local hips = V.new(item.CFrame.Position.X, y, item.CFrame.Position.Z) + way * (deep / 2 - 0.53)
			local foot = hips + way * 2.2
			if
				sat < SITTERS
				and spare(hips, 16)
				and allowed(hips.X, hips.Z)
				and (abs(hips.X) > 34 or abs(hips.Z) < 140)
				and site.hits(foot.X, foot.Z, y + 0.45, y + 4, 0.5) == nil
				and site.hits(hips.X, hips.Z, y + 2.1, y + 4.8, 0.3) == nil
				and site.hits(foot.X, foot.Z, y - 0.5, y - 0.05, 0.3) ~= nil
			then
				sat += 1
				table.insert(taken, hips)
				add({ Task = "sit", Phase = sat * 1.9 }, CF.lookAlong(hips, way), { sit = true }, near(hips))
				break
			end
		end
	end

	-- At the counters in front of the shops, with a cup.
	local drinking = 0
	for _, item in k.unit.Parent.Upper:GetDescendants() do
		if drinking >= DRINKERS then
			break
		end
		if not item:IsA("BasePart") or item.Name ~= "counter" then
			continue
		end
		local normal = if item.Size.X < item.Size.Z then V.new(1, 0, 0) else V.new(0, 0, 1)
		for _, s in { 1, -1 } do
			local spot = V.new(item.CFrame.Position.X, UP, item.CFrame.Position.Z) + normal * s * 1.9
			if free(spot.X, UP, spot.Z) and spare(spot, 12) then
				drinking += 1
				table.insert(taken, spot)
				local pose = CF.lookAlong(spot, -normal * s)
				add({ Task = "drink", Phase = drinking * 2.7 }, pose, { hold = true }, near(spot))
				break
			end
		end
	end

	-- Talking by a door, and looking into a window.
	local talks, lookers = 0, 0
	for i, door in order do
		local along = V.new(abs(door.out.Z), 0, abs(door.out.X)) * (if i % 2 == 0 then 5 else -5)
		if talks < TALKS and (i % 3 ~= 0 or lookers >= LOOKERS) then
			local mid = door.at + door.out * 3 + along
			local side = V.new(abs(door.out.Z), 0, abs(door.out.X)) * 1.05
			local a, b = mid - side, mid + side
			if free(a.X, UP, a.Z) and free(b.X, UP, b.Z) and spare(mid, 22) then
				talks += 1
				table.insert(taken, mid)
				add({ Task = "talk", Phase = talks * 1.7 }, CF.lookAt(a, b), nil, near(a))
				add({ Task = "talk", Phase = talks * 1.7 + 3.1 }, CF.lookAt(b, a), nil, near(b))
			end
		elseif lookers < LOOKERS then
			local spot = door.at + door.out * 1.8 + along
			if free(spot.X, UP, spot.Z) and spare(spot, 20, 0) then
				lookers += 1
				table.insert(taken, spot)
				add({ Task = "look", Phase = lookers * 2.9 }, CF.lookAlong(spot, -door.out), nil, near(spot))
			end
		end
	end
	Gatherings(k, site, {
		allowed = allowed,
		free = free,
		open = open,
		near = near,
		spare = spare,
	})
	print(
		`  people: {number} ({#doors} doors, {#lanes} lanes, {sat} sitting, {drinking} drinking, {talks} talks, {lookers} looking, {doorless} with no door)`
	)
end
