--!strict
-- Where each band of the falling tower is at time t. Pure: the server and every client get the same answer.
-- A pose is the band's middle (x, y) and its turn in degrees about Z, positive towards -x.

local TowerFall = {}

export type Pose = { x: number, y: number, angle: number }

-- `middle` is the band's middle as built, `half` half its size along x and y.
export type Band = { side: "W" | "E", index: number, x: number, y: number, halfX: number, halfY: number }

local function about(px: number, py: number, x: number, y: number, angle: number): (number, number)
	local c, s = math.cos(math.rad(angle)), math.sin(math.rad(angle))
	local dx, dy = x - px, y - py
	return px + dx * c - dy * s, py + dx * s + dy * c
end

local function leaning(config: any, band: Band, t: number): Pose
	local angle = config.lean * t * t
	local x, y = about(config.pivot.x, config.pivot.y, band.x, band.y, angle)
	return { x = x, y = y, angle = angle }
end

-- Height of a turned box's middle when it lies on `floor`.
local function resting(band: Band, floor: number, angle: number): number
	local c, s = math.abs(math.cos(math.rad(angle))), math.abs(math.sin(math.rad(angle)))
	return floor + band.halfX * s + band.halfY * c
end

local function eastDrop(config: any, t: number): number
	local s = math.max(t - config.eastStart, 0)
	return 0.5 * config.eastGravity * s * s
end

function TowerFall.strikeTime(config: any, band: Band): number
	if band.side == "W" then
		return config.west[band.index].strike
	end
	return config.eastStart + math.sqrt(2 * config.east[band.index].drop / config.eastGravity)
end

function TowerFall.pose(config: any, band: Band, time: number): Pose
	local t = math.clamp(time, 0, TowerFall.strikeTime(config, band))
	if band.side == "E" then
		local drop = eastDrop(config, t)
		local last = config.east[#config.east].drop
		local angle = config.eastTilt * math.min(drop / last, 1)
		local x, y = about(config.eastPivot.x, config.eastPivot.y, band.x, band.y, angle)
		return { x = x, y = y - drop, angle = angle }
	end
	local plan = config.west[band.index]
	if t <= plan.tear then
		return leaning(config, band, t)
	end
	-- Torn off: it keeps the speed it had and ends flat on its strike point.
	local from = leaning(config, band, plan.tear)
	local before = leaning(config, band, plan.tear - 0.01)
	local long = plan.strike - plan.tear
	local s = t - plan.tear
	local function path(p0: number, p1: number, v: number): number
		local u = s / long
		return p0 + v * s + (p1 - p0 - v * long) * u * u
	end
	return {
		x = path(from.x, plan.x, (from.x - before.x) / 0.01),
		y = path(from.y, resting(band, plan.floor, plan.angle), (from.y - before.y) / 0.01),
		angle = path(from.angle, plan.angle, (from.angle - before.angle) / 0.01),
	}
end

-- Studs per second and degrees per second at the moment of the strike.
function TowerFall.strikeSpeed(config: any, band: Band): (number, number, number)
	local t = TowerFall.strikeTime(config, band)
	local a, b = TowerFall.pose(config, band, t - 0.02), TowerFall.pose(config, band, t)
	return (b.x - a.x) / 0.02, (b.y - a.y) / 0.02, (b.angle - a.angle) / 0.02
end

return TowerFall
