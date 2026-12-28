--!strict
-- The two holographic fish, without Studio: their ways are closed and smooth, they keep apart, and no slab or strand
-- comes within a stud of the baked map, enters a shuttle lane or takes a portal's colour.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Config = require("../../../src/shared/Config/HoloFish")
local Lane = require("../../../src/client/Ambient/Path")
local Sky = require("../../../src/shared/Config/SkyTraffic")
local Space = require("./Space")

export type Result = { name: string, ok: boolean, detail: string }

local CLEAR = 1 -- studs a body or fin part keeps from the map
local CELL = 16
-- A sky craft at Config.scale reaches this far round its middle and this far above and below (the hauler is longest),
-- and every part of a fish keeps SKY studs from that.
local CRAFT, TALL, SKY = 14, 4, 12
local STEP = 0.25 -- seconds between the poses that are checked
local CYCLE = 512 -- Rime's whole cycle: the longest thing that repeats
local APART = 12 -- studs the two fish keep from each other

local function load(name: string, required: { [string]: any }): any
	local environment = {
		CFrame = roblox.CFrame,
		Vector3 = roblox.Vector3,
		require = function(at: string): any
			return required[at]
		end,
	}
	local path = `src/client/HoloFish/{name}.luau`
	return luau.load(fs.readFile(path), { debugName = path, environment = environment, injectGlobals = true })()
end

-- `calm`: Rime keeps to its ring and never dives (Current.FishDive is off), so one lap holds every pose.
return function(parts: { Space.Part }, calm: boolean?): { Result }
	local Path = load("Path", {})
	local Body = load("Body", { ["./Path"] = Path })
	local Fins = load("Fins", { ["./Path"] = Path, ["./Body"] = Body })
	local results: { Result } = {}
	local function result(name: string, ok: boolean, detail: string)
		table.insert(results, { name = name, ok = ok, detail = detail })
	end
	local paths: { [string]: any } = {
		cinder = Path.new(Config.fish.cinder.path),
		rime = Path.new(Config.fish.rime.path),
		calm = Path.new(Config.calmPath),
	}
	local periods: { [string]: number } = {
		cinder = Config.fish.cinder.path.period,
		rime = Config.fish.rime.path.period,
		calm = Config.calmPath.period,
	}
	local cycle = CYCLE
	if calm then
		paths.rime, periods.rime, cycle = paths.calm, periods.calm, periods.calm
	end

	-- The ways: closed, and no jumps in place or direction.
	local DT = 1 / 30
	for _, name in { "cinder", "rime", "calm" } do
		local path, period = paths[name], periods[name]
		local slowest, fastest, sharpest = math.huge, 0, 0
		local before = Path.at(path, Path.distance(path, period - DT))
		local heading = (Path.at(path, 0) - before).Unit
		for tick = 0, math.floor(period / DT) do
			local at = Path.at(path, Path.distance(path, (tick * DT) % period))
			local moved = at - before
			local speed = moved.Magnitude / DT
			slowest, fastest = math.min(slowest, speed), math.max(fastest, speed)
			if moved.Magnitude > 1e-4 then
				sharpest = math.max(sharpest, math.deg(math.acos(math.clamp(moved.Unit:Dot(heading), -1, 1))))
				heading = moved.Unit
			end
			before = at
		end
		local closed = (Path.at(path, 0) - Path.at(path, path.length - 0.01)).Magnitude <= 0.05
		result(
			`fish path {name}`,
			closed and slowest >= 6 and fastest <= 14 and sharpest <= 8,
			string.format(
				"%.0f studs in %d s, %.1f to %.1f studs/s, turns at most %.1f degrees a thirtieth%s",
				path.length,
				period,
				slowest,
				fastest,
				sharpest,
				if closed then "" else ", open"
			)
		)
	end
	local drift = 0
	for lap = 1, 6 do
		local at = Path.at(paths.rime, Path.distance(paths.rime, lap * 64))
		drift = math.max(drift, (at - Path.at(paths.rime, 0)).Magnitude)
	end
	result("fish meet at the same place", drift <= 8, string.format("Rime drifts at most %.1f studs", drift))

	-- The map, sorted into cells.
	local grid: { [string]: { any } } = {}
	for _, part in parts do
		local item = part.item
		if item.Transparency >= 1 or part.name:find("huttle") then
			continue
		end
		if item:FindFirstAncestor("Centre") and item:FindFirstAncestor("Moving") then
			continue -- the light cone: the fish dives through it
		end
		local rx, ry, rz = Space.reach(part)
		local p, grow = part.cf.Position, CLEAR + 1
		local box = {
			part = part,
			p = p,
			a = part.cf.RightVector,
			b = part.cf.UpVector,
			c = part.cf.LookVector,
			hx = part.size[1] / 2,
			hy = part.size[2] / 2,
			hz = part.size[3] / 2,
		}
		for x = (p.X - rx - grow) // CELL, (p.X + rx + grow) // CELL do
			for y = (p.Y - ry - grow) // CELL, (p.Y + ry + grow) // CELL do
				for z = (p.Z - rz - grow) // CELL, (p.Z + rz + grow) // CELL do
					local key = `{x} {y} {z}`
					grid[key] = grid[key] or {}
					table.insert(grid[key], box)
				end
			end
		end
	end

	-- The sky lanes (Config/SkyTraffic): the room each craft sweeps, and SKY studs round it.
	local swept: { any } = {}
	for index, lane in Sky.lanes do
		local way = Lane.new(lane.points, lane.corner)
		for d = 0, way.length, 2 do
			local x, z = Lane.at(way, d)
			table.insert(swept, { x = x, y = lane.y, z = z, lane = index })
		end
	end
	local sky: { [string]: { any } } = {}
	for _, at in swept do
		local reach = CRAFT + SKY
		for x = (at.x - reach) // CELL, (at.x + reach) // CELL do
			for z = (at.z - reach) // CELL, (at.z + reach) // CELL do
				local key = `{x} {z}`
				sky[key] = sky[key] or {}
				table.insert(sky[key], at)
			end
		end
	end
	local closest, skyWhere = math.huge, ""

	local nearest, where = math.huge, ""
	local lanes: { [string]: number } = {}
	local t = 0
	local function point(q: any)
		for _, at in sky[`{q.X // CELL} {q.Z // CELL}`] or {} do
			local x, y, z = q.X - at.x, q.Y - at.y, q.Z - at.z
			-- A craft is a low box: CRAFT out to the sides, TALL above and below its middle.
			local side = math.max(0, math.sqrt(x * x + z * z) - CRAFT)
			local height = math.max(0, math.abs(y) - TALL)
			local far = math.sqrt(side * side + height * height)
			if far < closest then
				closest, skyWhere =
					far,
					`lane {at.lane} at {string.format("%.2f", t)} s ({string.format(
						"%.0f %.0f %.0f",
						q.X,
						q.Y,
						q.Z
					)})`
			end
		end
		local radius = math.sqrt(q.X * q.X + q.Z * q.Z)
		if radius > 58 and radius < 83 and q.Y > 56.5 and q.Y < 71 then
			lanes.loop = lanes.loop or t
		end
		local z = math.abs(q.Z)
		if z > 18.5 and z < 41.5 and q.Y > 72.5 and q.Y < 88 and math.abs(q.X) < 314 then
			lanes.cross = lanes.cross or t
		end
		for _, box in grid[`{q.X // CELL} {q.Y // CELL} {q.Z // CELL}`] or {} do
			local d = q - box.p
			local x = math.max(0, math.abs(d:Dot(box.a)) - box.hx)
			local y = math.max(0, math.abs(d:Dot(box.b)) - box.hy)
			local k = math.max(0, math.abs(d:Dot(box.c)) - box.hz)
			local far = math.sqrt(x * x + y * y + k * k)
			if far < nearest then
				nearest, where = far, `{box.part.group}/{box.part.name} at {string.format("%.2f", t)} s`
			end
		end
	end
	local used = 0
	local spot: { any } = {} -- this tick's places of the fish being posed, for the gap between the two
	local function box(cf: any, size: any)
		used += 1
		local x, y, z =
			cf.RightVector * (size.X / 2), cf.UpVector * (size.Y / 2), cf.LookVector * (size.Z / 2)
		local p = cf.Position
		for _, a in { -1, 0, 1 } do
			for _, b in { -1, 0, 1 } do
				point(p + x * a + y * b + z)
				point(p + x * a + y * b - z)
			end
		end
	end
	local groups = {
		cinder = Fins.groups(Config, Config.fish.cinder),
		rime = Fins.groups(Config, Config.fish.rime),
	}
	local strands, slabs = 0, {}
	local apart, apartAt = math.huge, 0
	local lowTips = math.huge
	-- Every strand as the curve the beam draws, at a few points.
	local function strandsOf(name: string, path: any, nose: number, frames: any)
		local fish = (Config.fish :: any)[name]
		local tuck = frames[1].tuck
		local scale = 1 - Config.shrink * tuck
		for _, group in groups[name] do
			local carrier = Fins.pose(Config, fish, group, path, nose, t, tuck, 1)
			local middle = Fins.fold(Config, group.middle, tuck)
			for _, strand in group.strands do
				strands += 1
				local frame = frames[strand.seg].cf
				local z = (strand.seg - 0.5) * fish.segment
				local p0 = frame * ((strand.root - roblox.Vector3.new(0, 0, z)) * scale)
				local tip = Fins.fold(Config, strand.tip, tuck)
				local p3 = carrier * (tip - middle)
				local out, back = Fins.aims(Config, strand)
				local p1 = p0 + frame:VectorToWorldSpace(out * scale)
				local p2 = p3 - carrier:VectorToWorldSpace(back * scale)
				for i = 1, 8 do
					local u = i / 8
					local v = 1 - u
					local q = p0 * v ^ 3 + p1 * (3 * v * v * u) + p2 * (3 * v * u * u) + p3 * u ^ 3
					point(q)
					lowTips = math.min(lowTips, if q.Y > 60 then q.Y else math.huge)
				end
				table.insert(spot, p3)
				table.insert(spot, (p0 + p1 + p2 + p3) / 4)
			end
		end
	end
	for tick = 0, cycle / STEP - 1 do
		t = tick * STEP
		local sides = {}
		for _, name in Config.order do
			local fish = (Config.fish :: any)[name]
			local frames = {}
			local nose = Path.distance(paths[name], (t + fish.lead) % periods[name])
			Body.spine(Config, fish, paths[name], nose, t, 1, frames)
			spot = {}
			used = 0
			Body.pose(Config, fish, frames, function(_, cf: any, size: any)
				box(cf, size)
				table.insert(spot, cf.Position)
			end)
			slabs[name] = used
			strandsOf(name, paths[name], nose, frames)
			table.insert(sides, spot)
		end
		if tick % 2 == 0 then
			for _, p in sides[1] do
				for _, q in sides[2] do
					local far = (p - q).Magnitude
					if far < apart then
						apart, apartAt = far, t
					end
				end
			end
		end
	end
	result("fish keep apart", apart >= APART, string.format("closest %.1f studs at %.2f s", apart, apartAt))
	table.insert(results, {
		name = "fish clear of the map",
		ok = nearest >= CLEAR,
		detail = `{slabs.cinder} and {slabs.rime} slabs, {strands // (cycle / STEP)} strands, lowest high up at y {math.floor(
			lowTips
		)}, nearest {if nearest == math.huge
			then "nothing"
			else string.format("%.2f studs: %s", nearest, where)}`,
	})
	table.insert(results, {
		name = "fish out of the shuttle lanes",
		ok = next(lanes) == nil,
		detail = if next(lanes) == nil
			then "never inside"
			else `loop at {lanes.loop or "-"} s, crossing at {lanes.cross or "-"} s`,
	})

	table.insert(results, {
		name = "fish clear of the sky lanes",
		ok = closest >= SKY,
		detail = if closest == math.huge
			then "never near"
			else string.format("nearest %.1f studs from a craft: %s", closest, skyWhere),
	})

	local violet = {}
	local function hue(name: string, rgb: { number })
		local r, g, b = rgb[1], rgb[2], rgb[3]
		local high, low = math.max(r, g, b), math.min(r, g, b)
		local d = high - low
		if d == 0 or d / high <= 0.15 then
			return
		end
		local h = if high == r
			then ((g - b) / d) % 6
			elseif high == g then (b - r) / d + 2
			else (r - g) / d + 4
		if h * 60 > 245 and h * 60 < 330 then
			table.insert(violet, name)
		end
	end
	for name, fish in Config.fish do
		for part, look in fish.looks do
			hue(`{name} {part}`, look.rgb)
		end
		for i, rgb in fish.strand do
			hue(`{name} strand {i}`, rgb)
		end
	end
	hue("eye", Config.eye.rgb)
	hue("light", Config.light.rgb)
	table.insert(results, {
		name = "fish has no violet",
		ok = #violet == 0,
		detail = if #violet == 0 then "hue 245 to 330 is free for portals" else table.concat(violet, ", "),
	})
	return results
end
