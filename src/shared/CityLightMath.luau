--!strict
-- The pure maths of the city's light (src/client/CityLight): which of the two looks the camera gets, and which lamps
-- throw shadows. Tested in tests/unit/CityLightMath.spec.luau.

local CityLightMath = {}

-- 0 below `from`, 1 above `to`, smooth between.
function CityLightMath.smoothstep(y: number, from: number, to: number): number
	local t = math.clamp((y - from) / (to - from), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Where the blend stands after `step` seconds. `moved` is how far the camera went in this frame: after a jump
-- (a portal, a gate, a respawn) the new look is there at once.
function CityLightMath.ease(
	current: number,
	target: number,
	step: number,
	seconds: number,
	moved: number,
	jump: number
): number
	if moved > jump then
		return target
	end
	return current + (target - current) * (1 - math.exp(-step / seconds))
end

export type Lamp = { rank: number, distance: number, lit: boolean }
export type ShadowRule = { on: number, off: number, closer: number, switches: number }

-- Which lamps to switch so that the best `budget` of them throw shadows. `rank` orders them (smaller is better),
-- `distance` decides whether one may: on within `rule.on`, off beyond `rule.off`. A new lamp must beat the one it
-- replaces by `rule.closer`, and at most `rule.switches` lamps change in one call. Returns indices into `lamps`.
function CityLightMath.shadows(lamps: { Lamp }, budget: number, rule: ShadowRule): ({ number }, { number })
	local on: { number }, off: { number } = {}, {}
	local holders: { number }, waiting: { number } = {}, {}
	local left = rule.switches
	local count = 0
	for index, lamp in lamps do
		if lamp.lit then
			count += 1
			if lamp.distance > rule.off then
				if left > 0 then
					left -= 1
					table.insert(off, index)
					count -= 1
				end
			else
				table.insert(holders, index)
			end
		elseif lamp.distance < rule.on then
			table.insert(waiting, index)
		end
	end
	local function better(a: number, b: number): boolean
		return lamps[a].rank < lamps[b].rank
	end
	table.sort(holders, better)
	table.sort(waiting, better)
	-- Over the budget (it shrank): the worst go.
	while left > 0 and count > budget and #holders > 0 do
		left -= 1
		count -= 1
		table.insert(off, table.remove(holders) :: number)
	end
	for _, index in waiting do
		if left <= 0 then
			break
		end
		if count < budget then
			left -= 1
			count += 1
			table.insert(on, index)
		else
			local worst = holders[#holders]
			-- A swap is two changes.
			if not worst or left < 2 or lamps[index].rank > lamps[worst].rank - rule.closer then
				break
			end
			left -= 2
			table.remove(holders)
			table.insert(off, worst)
			table.insert(on, index)
		end
	end
	return on, off
end

-- What the graphics setting can carry: 1 low (saved quality 1 to 3), 2 middle (4 to 6), 3 high (7 to 10, or
-- Automatic, which is 0).
function CityLightMath.tier(saved: number): number
	return if saved == 0 or saved >= 7 then 3 elseif saved >= 4 then 2 else 1
end

return CityLightMath
