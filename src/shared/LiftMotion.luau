--!strict
-- Where a lift is and which stop it takes next. Pure: server and client get the same answer from the same numbers.

export type Rule = { speed: number, accel: number, doorTime: number, patience: number }
-- The car leaves `from` at `leaveAt` for `to`. from == to: it stands there.
export type State = { from: number, to: number, leaveAt: number }
-- `stop` is the stop the car is docked at, `open` how far its doors are open (0 to 1).
export type Pose = { y: number, stop: number?, open: number, arrived: boolean }

local LiftMotion = {}

-- Whether a body is in the car. `over` is its root in the frame of the car (only x and z count), `feet` the height of
-- its soles above the car's floor.
function LiftMotion.aboard(over: Vector3, feet: number, half: number, height: number): boolean
	return math.abs(over.X) <= half and math.abs(over.Z) <= half and feet >= -2.5 and feet <= height
end

-- Where a body in the shaft but outside the car belongs: how far it must move up or down to stand on the car's
-- floor, or nil if it is in the car, beside the shaft or on top of it. `head` is the height of the shaft's head above
-- the car's floor.
function LiftMotion.rescue(over: Vector3, feet: number, half: number, height: number, head: number): number?
	if math.abs(over.X) > half or math.abs(over.Z) > half then
		return nil
	end
	if feet < -2.5 or (feet > height and feet < head) then
		return 0.05 - feet
	end
	return nil
end

-- Where "down" in the car goes: home, or from there and below to the lowest stop.
function LiftMotion.down(at: number, home: number): number
	return if at > home then home else 1
end

-- The stops "up" also opens at for a moment on its way from `at` to the top: those between home and the top that lie
-- ahead. In the towers that is the gallery.
function LiftMotion.passes(at: number, home: number, top: number): { number }
	local list = {}
	for stop = math.max(at, home) + 1, top - 1 do
		table.insert(list, stop)
	end
	return list
end

function LiftMotion.travelTime(distance: number, rule: Rule): number
	local d = math.abs(distance)
	local ramp = rule.speed * rule.speed / rule.accel
	if d >= ramp then
		return d / rule.speed + rule.speed / rule.accel
	end
	return 2 * math.sqrt(d / rule.accel)
end

-- How far along a trip of `d` studs the car is, `t` seconds after it left.
local function covered(d: number, t: number, rule: Rule): number
	local total = LiftMotion.travelTime(d, rule)
	if t <= 0 then
		return 0
	elseif t >= total then
		return d
	end
	local ramp = math.min(rule.speed / rule.accel, total / 2)
	if t < ramp then
		return rule.accel * t * t / 2
	elseif t > total - ramp then
		local left = total - t
		return d - rule.accel * left * left / 2
	end
	return rule.accel * ramp * ramp / 2 + rule.accel * ramp * (t - ramp)
end

function LiftMotion.arrival(stops: { number }, state: State, rule: Rule): number
	return state.leaveAt + LiftMotion.travelTime(stops[state.to] - stops[state.from], rule)
end

function LiftMotion.pose(stops: { number }, state: State, now: number, rule: Rule): Pose
	local a, b = stops[state.from], stops[state.to]
	if state.from == state.to then
		return { y = a, stop = state.to, open = 1, arrived = true }
	end
	if now <= state.leaveAt then
		return {
			y = a,
			stop = state.from,
			open = math.clamp((state.leaveAt - now) / rule.doorTime, 0, 1),
			arrived = false,
		}
	end
	local arrive = LiftMotion.arrival(stops, state, rule)
	if now >= arrive then
		return {
			y = b,
			stop = state.to,
			open = math.clamp((now - arrive) / rule.doorTime, 0, 1),
			arrived = true,
		}
	end
	local way = if b > a then 1 else -1
	return {
		y = a + way * covered(math.abs(b - a), now - state.leaveAt, rule),
		stop = nil,
		open = 0,
		arrived = false,
	}
end

-- The next stop for a car docked at `at` that last went `way` (1 up, -1 down). `calls` is when each waiting stop was
-- called. A call older than `patience` goes first; otherwise the car serves what lies ahead, then turns round.
function LiftMotion.choose(
	at: number,
	way: number,
	calls: { [number]: number },
	now: number,
	rule: Rule
): number?
	local oldest: number? = nil
	for stop, since in calls do
		if
			stop ~= at and (not oldest or since < calls[oldest] or (since == calls[oldest] and stop < oldest))
		then
			oldest = stop
		end
	end
	if not oldest then
		return nil
	end
	if now - calls[oldest] > rule.patience then
		return oldest
	end
	for _, direction in { way, -way } do
		local best: number? = nil
		for stop in calls do
			if (stop - at) * direction > 0 and (not best or math.abs(stop - at) < math.abs(best - at)) then
				best = stop
			end
		end
		if best then
			return best
		end
	end
	return oldest
end

return LiftMotion
