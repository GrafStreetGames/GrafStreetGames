--!strict
-- From a grid of eye points on both heights of a lobby: how many ways in can one of them see? Glass is see-through.
local roblox = require("@lune/roblox")

local V = roblox.Vector3
local STEP, EYE = 3, 4.5

type Solid = { cf: any, half: any }

-- Does the segment a..b cross the box?
local function crosses(s: Solid, a: any, b: any): boolean
	local p, q = s.cf:PointToObjectSpace(a), s.cf:PointToObjectSpace(b)
	local d = q - p
	local t0, t1 = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local from, way, half = (p :: any)[axis], (d :: any)[axis], (s.half :: any)[axis]
		if math.abs(way) < 1e-9 then
			if math.abs(from) > half then
				return false
			end
		else
			local u, v = (-half - from) / way, (half - from) / way
			t0, t1 = math.max(t0, math.min(u, v)), math.min(t1, math.max(u, v))
			if t0 > t1 then
				return false
			end
		end
	end
	return true
end

return function(b: any): { most: number, where: string }
	local solids: { Solid } = {}
	for _, item in b.unit:GetDescendants() do
		if item:IsA("BasePart") and item.Transparency < 0.5 then
			table.insert(solids, { cf = item.CFrame, half = item.Size / 2 })
		end
	end
	local function inside(at: any): boolean
		for _, s in solids do
			local p = s.cf:PointToObjectSpace(at)
			if math.abs(p.X) < s.half.X and math.abs(p.Y) < s.half.Y and math.abs(p.Z) < s.half.Z then
				return true
			end
		end
		return false
	end
	-- Is something to stand on just below?
	local function floored(at: any): boolean
		for _, s in solids do
			if crosses(s, at, at - V.new(0, EYE + 0.5, 0)) then
				return true
			end
		end
		return false
	end
	local most, where = 0, "none"
	for _, y in { EYE, 14 + EYE } do
		for x = -45, 45, STEP do
			for z = 2, 69, STEP do
				local eye = b.frame * V.new(x, y, z)
				if inside(eye) or not floored(eye) then
					continue
				end
				local count = 0
				for _, way in b.lobby.ways do
					local clear = true
					for _, s in solids do
						if crosses(s, eye, way.at) then
							clear = false
							break
						end
					end
					if clear then
						count += 1
					end
				end
				if count > most then
					most, where = count, `x {x} y {y} z {z}`
				end
			end
		end
	end
	return { most = most, where = where }
end
