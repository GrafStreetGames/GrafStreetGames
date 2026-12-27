--!strict
-- Where a shuttle is at a time. Pure numbers: the simulation, the bake and `lune run test-city` use the same function.
local ShuttleTimetable = {}

export type Route = {
	kind: string,
	y: number,
	radius: number?,
	z: number?,
	stops: { number },
	cruise: number,
	accel: number,
	dwell: number,
}
export type Pose = {
	x: number,
	y: number,
	z: number,
	yaw: number, -- the nose is the look vector of CFrame.Angles(0, yaw, 0)
	vx: number,
	vz: number,
	turn: number, -- radians a second round +y
	docked: boolean,
}

-- Seconds for one leg and the top speed on it: speed up, cruise, slow down.
local function leg(length: number, cruise: number, accel: number): (number, number)
	if length >= cruise * cruise / accel then
		return length / cruise + cruise / accel, cruise
	end
	local seconds = 2 * math.sqrt(length / accel)
	return seconds, accel * seconds / 2
end

local function progress(
	length: number,
	seconds: number,
	top: number,
	accel: number,
	at: number
): (number, number)
	local ramp = top / accel
	if at < ramp then
		return accel * at * at / 2, accel * at
	elseif at > seconds - ramp then
		local left = seconds - at
		return length - accel * left * left / 2, accel * left
	end
	return top * ramp / 2 + top * (at - ramp), top
end

-- The distance to the next stop. A loop goes on round; a line goes to the next x.
local function step(route: Route, index: number): (number, number)
	local from = route.stops[index]
	local to = route.stops[index % #route.stops + 1]
	if route.kind == "loop" then
		return from, (to - from) % 360 * math.pi / 180 * (route.radius :: number)
	end
	return from, to - from
end

function ShuttleTimetable.period(route: Route): number
	local total = 0
	for index = 1, #route.stops do
		local _, length = step(route, index)
		total += route.dwell + leg(math.abs(length), route.cruise, route.accel)
	end
	return total
end

function ShuttleTimetable.pose(route: Route, mirror: boolean, t: number): Pose
	local at = t % ShuttleTimetable.period(route)
	local from, travelled, speed, docked = 0, 0, 0, true
	for index = 1, #route.stops do
		local start, length = step(route, index)
		local seconds, top = leg(math.abs(length), route.cruise, route.accel)
		from = start
		if at < route.dwell then
			travelled, speed = 0, 0
			break
		end
		at -= route.dwell
		if at < seconds then
			local far, v = progress(math.abs(length), seconds, top, route.accel, at)
			local way = if length < 0 then -1 else 1
			travelled, speed, docked = far * way, v * way, false
			break
		end
		at -= seconds
		travelled, speed = length, 0
	end
	local pose: Pose
	if route.kind == "loop" then
		local r = route.radius :: number
		local angle = math.rad(from) + travelled / r
		local c, s = math.cos(angle), math.sin(angle)
		pose = {
			x = r * c,
			y = route.y,
			z = r * s,
			yaw = math.pi - angle,
			vx = -s * speed,
			vz = c * speed,
			turn = -speed / r,
			docked = docked,
		}
	else
		pose = {
			x = from + travelled,
			y = route.y,
			z = route.z :: number,
			yaw = -math.pi / 2,
			vx = speed,
			vz = 0,
			turn = 0,
			docked = docked,
		}
	end
	if mirror then
		pose.x, pose.z = -pose.x, -pose.z
		pose.vx, pose.vz = -pose.vx, -pose.vz
		pose.yaw += math.pi
	end
	return pose
end

return ShuttleTimetable
