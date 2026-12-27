--!strict
-- The holographic fish, without Studio: its way is closed and smooth, the swimming wave does what it says, and no part
-- of the body or a fin comes within a stud of the baked map, enters a shuttle lane or takes a portal's colour.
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
-- and every part of the fish and its followers keeps SKY studs from that.
local CRAFT, TALL, SKY = 14, 4, 12
local STEP = 0.25 -- seconds between the poses that are checked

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

return function(parts: { Space.Part }): { Result }
	local Path = load("Path", {})
	local Body = load("Body", { ["./Path"] = Path })
	local results: { Result } = {}
	local path = Path.new(Config)

	-- The way: closed, and no jumps in place or direction.
	local wrong = {}
	if (Path.at(path, 0) - Path.at(path, path.length - 0.01)).Magnitude > 0.05 then
		table.insert(wrong, "open")
	end
	local DT = 1 / 30
	local slowest, fastest, sharpest = math.huge, 0, 0
	local before = Path.at(path, Path.distance(path, Config.period - DT))
	local heading = (Path.at(path, 0) - before).Unit
	for tick = 0, math.floor(Config.period / DT) do
		local at = Path.at(path, Path.distance(path, (tick * DT) % Config.period))
		local moved = at - before
		local speed = moved.Magnitude / DT
		slowest, fastest = math.min(slowest, speed), math.max(fastest, speed)
		if moved.Magnitude > 1e-4 then
			sharpest = math.max(sharpest, math.deg(math.acos(math.clamp(moved.Unit:Dot(heading), -1, 1))))
			heading = moved.Unit
		end
		before = at
	end
	if slowest < 16 or fastest > 35 or sharpest > 8 then
		table.insert(wrong, "not smooth")
	end
	table.insert(results, {
		name = "fish path",
		ok = #wrong == 0,
		detail = string.format(
			"%.0f studs in %d s, %.0f to %.0f studs/s, turns at most %.1f degrees a thirtieth %s",
			path.length,
			Config.period,
			slowest,
			fastest,
			sharpest,
			table.concat(wrong, ", ")
		),
	})

	-- The wave: small at the nose, wide at the tail, quiet when tucked, running backwards; the spine holds together.
	local waves = {}
	local function expect(ok: boolean, what: string)
		if not ok then
			table.insert(waves, what)
		end
	end
	local w = Config.wave
	expect(math.abs(Body.amplitude(Config, 0, 0) - w.base) < 1e-9, "nose")
	expect(math.abs(Body.amplitude(Config, 1, 0) - (w.base + w.gain)) < 1e-9, "tail")
	expect(Body.amplitude(Config, 1, 1) < 0.6 * Body.amplitude(Config, 1, 0), "tucked")
	-- The same phase is found further back a moment later.
	local later = w.long * w.rate * 0.5
	local function phase(d: number, t: number): number
		return Body.wave(Config, d, t, 0) / Body.amplitude(Config, d / Config.length, 0)
	end
	expect(math.abs(phase(20, 3) - phase(20 + later, 3.5)) < 1e-6, "direction")
	local frames = {}
	local least, most = math.huge, 0
	for tick = 0, Config.period / STEP - 1 do
		Body.spine(Config, path, tick * STEP, 1, frames)
		for j = 2, Config.frames do
			local gap = (frames[j].cf.Position - frames[j - 1].cf.Position).Magnitude
			least, most = math.min(least, gap), math.max(most, gap)
		end
	end
	expect(least > 2.5 and most < 4.3, "spine tears")
	table.insert(results, {
		name = "fish wave",
		ok = #waves == 0,
		detail = string.format("spine frames %.2f to %.2f apart %s", least, most, table.concat(waves, ", ")),
	})

	-- The map, sorted into cells.
	local grid: { [string]: { any } } = {}
	for _, part in parts do
		local item = part.item
		if item.Transparency >= 1 or part.name:find("huttle") or part.name == "route dash" then
			continue
		end
		if item:FindFirstAncestor("Centre") and item:FindFirstAncestor("Moving") then
			continue -- the iris ring and the light cone: the fish dives through them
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
	local count = 0
	local function emit(_: string, _: number, cf: any, size: any)
		count += 1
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
	local body = 0
	for tick = 0, Config.period / STEP - 1 do
		t = tick * STEP
		Body.spine(Config, path, t, 1, frames)
		count = 0
		Body.pose(Config, frames, t, 1, emit)
		body = count
		Body.followers(Config, path, t, 1, emit)
	end
	table.insert(results, {
		name = "fish clear of the map",
		ok = nearest >= CLEAR,
		detail = `{body} body and fin parts, nearest {if nearest == math.huge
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
		if h * 60 > 245 and h * 60 < 310 then
			table.insert(violet, name)
		end
	end
	for name, look in Config.looks do
		hue(name, look.rgb)
	end
	hue("light", Config.light.rgb)
	table.insert(results, {
		name = "fish has no violet",
		ok = #violet == 0,
		detail = if #violet == 0 then "hue 245 to 310 is free for portals" else table.concat(violet, ", "),
	})
	return results
end
