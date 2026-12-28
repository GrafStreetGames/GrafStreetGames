--!strict
-- SKETCH TOOL. Runs the real wall-run rules (src/simulation/MovementRules) along a wall of flat segments that turns
-- by a few degrees at every joint. The rays are those of Traversal.Probe, worked out on the drawing; the body is a
-- circle that cannot enter the wall. Not the engine: no real collision, no camera, no network.
-- Usage: lune run tools/city-mass/curve-run
local V = require("@lune/roblox").Vector3.new
local Rules = require("../../src/simulation/MovementRules")
local config = require("../../src/shared/Config/MovementConfig")

local HALF, HZ = 1, 60
local zero, up = V(0, 0, 0), V(0, 1, 0)

local function try(angle: number, long: number, outside: boolean, steer: boolean)
	-- The wall as a line of corners; the runner has it on the left, normals point to +z at the start.
	local corners, normals = { V(-20, 0, 0) }, {}
	local heading = 0
	for i = 1, 40 do
		local dir = V(math.cos(heading), 0, math.sin(heading))
		table.insert(normals, V(-math.sin(heading), 0, math.cos(heading)))
		table.insert(corners, corners[i] + dir * (if i == 1 then 20 + long / 2 else long))
		heading += math.rad(angle) * (if outside then -1 else 1)
	end
	-- Nearest hit of a level ray.
	local function ray(from: any, dir: any, reach: number): (any?, number)
		local best, found = reach, nil
		for i, n in normals do
			local toward = dir:Dot(n)
			if toward < -1e-6 then
				local t = (corners[i] - from):Dot(n) / toward
				local at = from + dir * t
				local along = corners[i + 1] - corners[i]
				local u = (at - corners[i]):Dot(along) / along:Dot(along)
				if t >= 0 and t <= best and u >= 0 and u <= 1 then
					best, found = t, n
				end
			end
		end
		return found, best
	end
	local s: any = {
		State = "Airborne",
		StateAt = 0,
		PrevButtons = 0,
		WasGrounded = false,
		JumpAvailable = false,
		CoyoteUntil = -1,
		BufferUntil = -1,
		SlideReadyAt = 0,
		Fuel = 0,
		JetReadyAt = 0,
		JetArmed = false,
		WallCount = 0,
		WallReadyAt = 0,
		LastWallNormal = zero,
		RunNormal = zero,
		RunUntil = -1,
		WallSeenUntil = -1,
		MantleTarget = zero,
		MantleReadyAt = 0,
	}
	local pos, vel = V(0, 0, HALF + 0.3), V(41, 0, 0)
	local now, ran, slowest, gap, faces = 10, 0, math.huge, 0, 1
	local lastFace, started = nil, false
	for _ = 1, 2 * HZ do
		local dt = 1 / HZ
		local flat = V(vel.X, 0, vel.Z)
		local wish = if steer and s.RunNormal.Magnitude > 0.5 then up:Cross(s.RunNormal) else V(1, 0, 0)
		if wish:Dot(flat) < 0 then
			wish = -wish
		end
		local hit: any? = nil
		local side = wish:Cross(up)
		local align, near = math.huge, math.huge
		local ahead, dist = ray(pos, flat.Unit, HALF + config.WallReach)
		if ahead and ahead:Dot(flat.Unit) < -0.5 then
			hit = ahead
		else
			for _, dir in { V(1, 0, 0), V(-1, 0, 0), V(0, 0, 1), V(0, 0, -1), wish, side, -side } do
				local n
				n, dist = ray(pos, dir, HALF + config.WallReach + config.WallHoldReach)
				if n then
					local held = n:Dot(s.RunNormal) >= config.SameWallDot
					if held or dist <= HALF + config.WallReach then
						local a = if held and wish:Dot(n) <= config.WallRunIntent
							then -1
							else math.abs(n:Dot(wish))
						if a < align or (a == align and dist < near) then
							hit, align, near = n, a, dist
						end
					end
				end
			end
		end
		local r = Rules.Step(
			s,
			{
				now = now,
				dt = dt,
				velocity = vel,
				normal = up,
				up = up,
				wish = wish,
				grounded = false,
				buttons = 0,
				sprint = true,
				gravity = V(0, -196.2, 0),
				passiveTangentAccel = zero,
				wallNormal = hit,
				look = wish,
				height = 10,
				brush = false,
			} :: any,
			config
		)
		s = r.next
		vel += r.kick + (r.accel + V(0, -196.2, 0)) * dt
		if s.State == "WallRun" then
			started = true
			ran += dt
			slowest = math.min(slowest, V(vel.X, 0, vel.Z).Magnitude)
			if lastFace and lastFace:Dot(s.RunNormal) < 0.9999 then
				faces += 1
			end
			lastFace = s.RunNormal
		elseif started then
			break
		end
		pos += V(vel.X, 0, vel.Z) * dt
		-- The body stays out of the wall and loses the speed into it.
		local close = math.huge
		for i, n in normals do
			local a, b = corners[i], corners[i + 1]
			local along = b - a
			local u = math.clamp((pos - a):Dot(along) / along:Dot(along), 0, 1)
			local off = pos - (a + along * u)
			close = math.min(close, off.Magnitude)
			if off.Magnitude < HALF and off:Dot(n) > 0 then
				local o = off.Unit
				pos += o * (HALF - off.Magnitude)
				vel -= o * math.min(0, vel:Dot(o))
			end
		end
		if s.State == "WallRun" then
			gap = math.max(gap, close - HALF)
		end
		now += dt
	end
	return ran, faces, slowest, gap
end

for _, outside in { true, false } do
	for _, steer in { true, false } do
		print(
			`{if outside then "OUTSIDE" else "INSIDE"} of the curve, {if steer
				then "view follows the wall"
				else "view never turns"}`
		)
		for _, angle in { 0, 5, 7, 9, 10, 12, 15, 18, 20, 25, 30 } do
			local ran, faces, slowest, gap = try(angle, 20, outside, steer)
			print(
				string.format(
					"  %2d deg: %.2f s, %d faces, slowest %.1f, off the wall at most %.2f",
					angle,
					ran,
					faces,
					slowest,
					gap
				)
			)
		end
	end
end
