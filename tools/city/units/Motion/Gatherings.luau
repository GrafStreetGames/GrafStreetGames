--!strict
-- Where people may gather: far more places than the map could hold as people. Only the places are baked (one
-- Configuration for each group, under City/Motion/Crowd); src/client/CityMotion/Crowd fills those round the camera.
-- A group stands with something at its back (a shop front, a planter, a rail, a hedge), so that it stays at the edges
-- and out of the ways that are fought over. The places of one group: At1.. (pose at the feet) and Task1..
local Kit = require("../../kit")
local Layout = require("../../layout")
local Site = require("./Site")

export type Ground = {
	allowed: (number, number) -> boolean,
	free: (number, number, number) -> boolean,
	open: (any, any) -> boolean,
	near: (any) -> { { at: any, out: any } },
	spare: (any, number, number?) -> boolean,
}

local APART = 24 -- studs between the middles of two groups
local MOST_GROUPS, MOST_IN_ONE, FEWEST = 190, 8, 4

return function(k: Kit.Kit, site: Site.Site, ground: Ground)
	local CF, V = k.CF, k.V
	local abs, cos, sin, rad, floor = math.abs, math.cos, math.sin, math.rad, math.floor

	local function hash(a: number, b: number): number
		return abs(sin(a * 12.9898 + b * 78.233) * 43758.5453) % 1
	end

	-- What draws people: benches, counters, the feet of the stairs, the rims of the courts.
	type Draw = { at: any, worth: number }
	local draws: { Draw } = {}
	local seats, counters = {}, {}
	for _, item in k.unit.Parent:GetDescendants() do
		if not item:IsA("BasePart") then
			continue
		end
		if item.Name == "seat" or item.Name == "bed seat" then
			table.insert(seats, item)
			table.insert(draws, { at = item.CFrame.Position, worth = 4 })
		elseif item.Name == "counter" then
			table.insert(counters, item)
			table.insert(draws, { at = item.CFrame.Position, worth = 5 })
		end
	end
	for _, s in Layout.stairs do
		table.insert(draws, { at = V.new(s.low[1], Layout.UP, s.low[2]), worth = 3 })
	end

	local function worth(p: any): number
		local best = 0
		for _, draw in draws do
			if draw.worth > best and (draw.at - p).Magnitude < 16 then
				best = draw.worth
			end
		end
		local court = Layout.court(p.X, p.Z)
		if court < 62 then
			best = math.max(best, 3)
		end
		if Layout.radius(p.X, p.Z) < 140 then
			best += 2 -- the round plaza is what everybody looks at
		end
		return best
	end

	local ways = { V.new(1, 0, 0), V.new(-1, 0, 0), V.new(0, 0, 1), V.new(0, 0, -1) }
	-- The open side of a spot with something behind it, or nil.
	local function backed(p: any): (any?, any?)
		for _, way in ways do
			for _, high in { 1.1, 3.4 } do
				local d = site.ray(p + V.new(0, high, 0), way, 4.5)
				if d and d > 0.9 then
					return -way, p + way * (d - 1.3)
				end
			end
		end
		return nil, nil
	end

	type Spot = { at: any, open: any, worth: number }
	local spots: { Spot } = {}
	for _, y in { Layout.UP, Layout.TERRACE, Layout.RING } do
		for x = -430, 430, 6 do
			for z = -440, 440, 6 do
				local p = V.new(x, y, z)
				-- Nobody on the glass roof: they would hide what goes on below it.
				if Layout.radius(x, z) < 47 or not ground.free(x, y, z) then
					continue
				end
				local open, at = backed(p)
				if open and at and ground.free(at.X, y, at.Z) then
					table.insert(spots, { at = at, open = open, worth = worth(at) })
				end
			end
		end
	end
	table.sort(spots, function(a, b)
		if a.worth ~= b.worth then
			return a.worth > b.worth
		end
		return hash(a.at.X, a.at.Z) > hash(b.at.X, b.at.Z)
	end)

	local folder = k.I.new("Folder")
	folder.Name = "Crowd"
	folder.Parent = k.unit
	local middles: { any } = {}
	local seated: { any } = {}
	local groups, people, walking = 0, 0, 0

	for _, spot in spots do
		if groups >= MOST_GROUPS then
			break
		end
		local mid = spot.at
		local close = false
		-- Closer together where the fights are looked at: the round plaza and the courts.
		local apart = if Layout.court(mid.X, mid.Z) < 75 or Layout.radius(mid.X, mid.Z) < 140
			then APART - 4
			else APART
		for _, other in middles do
			close = close or ((other - mid).Magnitude < apart)
		end
		if close then
			continue
		end
		local open = spot.open
		local along = V.new(abs(open.Z), 0, abs(open.X))
		local members: { { pose: any, task: string } } = {}
		local taken: { any } = {}
		local function fits(p: any, gap: number): boolean
			if
				Layout.radius(p.X, p.Z) < 46
				or not ground.free(p.X, p.Y, p.Z)
				or not ground.spare(p, gap, 1)
			then
				return false
			end
			for _, q in taken do
				if (p - q).Magnitude < 1.55 then
					return false
				end
			end
			return true
		end
		local function add(pose: any, task: string)
			table.insert(members, { pose = pose, task = task })
			table.insert(taken, pose.Position)
		end

		-- On the benches close by.
		for _, item in seats do
			local size, cf = item.Size, item.CFrame
			local centre = cf.Position
			local y = centre.Y + size.Y / 2 - 2
			if abs(y - mid.Y) > 1 or (V.new(centre.X, y, centre.Z) - mid).Magnitude > 13 then
				continue
			end
			local sides = 0
			for turn, way in { cf.LookVector, -cf.LookVector, cf.RightVector, -cf.RightVector } do
				local deep = abs(way:Dot(cf.RightVector)) * size.X + abs(way:Dot(cf.LookVector)) * size.Z
				local wide = size.X + size.Z - deep
				if #members >= 6 or sides >= 2 or deep > wide + 1 then
					continue
				end
				local shift = (hash(centre.X + turn, centre.Z) - 0.5) * math.max(0, wide - 3)
				local across = V.new(-way.Z, 0, way.X)
				local hips = V.new(centre.X, y, centre.Z) + way * (deep / 2 - 0.53) + across * shift
				local foot = hips + way * 2.2
				local alone = true
				for _, other in seated do
					alone = alone and (other - hips).Magnitude > 2.4
				end
				if
					alone
					and ground.allowed(hips.X, hips.Z)
					and site.hits(foot.X, foot.Z, y + 0.45, y + 4, 0.5) == nil
					and site.hits(hips.X, hips.Z, y + 2.1, y + 4.8, 0.3) == nil
					and site.hits(foot.X, foot.Z, y - 0.5, y - 0.05, 0.3) ~= nil
					and ground.spare(hips, 2.5, 0)
				then
					sides += 1
					table.insert(seated, hips)
					add(CF.lookAlong(hips, way), "sit")
				end
			end
		end

		-- Standing along what is at their back, in two loose rows: talking in pairs, looking, drinking.
		for n = 0, 10 do
			if #members >= MOST_IN_ONE then
				break
			end
			local side = if n % 2 == 0 then 1 else -1
			local i = math.ceil(n / 2) * side
			local roll = hash(mid.X + i * 7, mid.Z - i * 3)
			local deep = if roll > 0.55 then 1.7 + (roll - 0.55) * 3.5 else roll * 1.8
			local p = mid + along * (i * 1.9 + (roll - 0.5) * 0.5) + open * deep
			if not fits(p, 1.6) then
				continue
			end
			local mate = p + along * 1.9 * side
			if roll > 0.3 and roll < 0.75 and #members < MOST_IN_ONE - 1 and fits(mate, 1.6) then
				add(CF.lookAt(p, mate), "talk")
				add(CF.lookAt(mate, p), "talk")
			elseif roll >= 0.75 then
				add(CF.lookAlong(p, -open), "look")
			else
				local task = "stand"
				for _, counter in counters do
					if (counter.CFrame.Position - p).Magnitude < 7 then
						task = "drink"
						break
					end
				end
				add(CF.lookAlong(p, CF.Angles(0, (roll - 0.15) * 4, 0) * open), task)
			end
		end
		if #members < FEWEST then
			continue
		end

		groups += 1
		people += #members
		table.insert(middles, mid)
		local record = k.I.new("Configuration")
		record.Name = "Group"
		record:SetAttribute("Middle", mid)
		for i, member in members do
			record:SetAttribute("At" .. i, member.pose)
			record:SetAttribute("Task" .. i, member.task)
		end
		local found = 0
		local doors = ground.near(mid)
		table.sort(doors, function(a, b)
			return (a.at - mid).Magnitude < (b.at - mid).Magnitude
		end)
		for _, door in doors do
			if found >= 4 then
				break
			end
			if abs(door.at.Y - mid.Y) < 1 and ground.open(mid, door.at + door.out * 1.2) then
				found += 1
				record:SetAttribute("Door" .. found, door.at)
			end
		end
		-- One or two who stroll past in front of the group.
		for _, depth in { 4.6, 6.4 } do
			local from, to = 0, 0
			for _, sign in { 1, -1 } do
				local reach = 0
				for s = 2, 18, 2 do
					local p = mid + open * depth + along * s * sign
					if not ground.free(p.X, p.Y, p.Z) or not ground.spare(p, 1.5, 0.6) then
						break
					end
					reach = s
				end
				if sign > 0 then
					to = reach
				else
					from = -reach
				end
			end
			local a, b = mid + open * depth + along * from, mid + open * depth + along * to
			if to - from >= 12 and ground.open(a, b) then
				walking += 1
				record:SetAttribute("LaneA", a)
				record:SetAttribute("LaneB", b)
				break
			end
		end
		record.Parent = folder
	end
	print(`  gatherings: {groups} groups, {people} places, {walking} with a stroller (from {#spots} spots)`)
end
