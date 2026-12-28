--!strict
-- No two faces that look different may share a plane: the screen flickers there. Kit parts butt and overlap freely, so
-- this runs over the finished map with the clip check's own flicker finder and moves one face of each such pair by
-- STEP, too little to see or to catch on. The smaller part (the detail) comes proud; where it may not be touched, the
-- other one steps back.
local roblox = require("@lune/roblox")

local Clip = require("../../city/check/Clip")

local V3 = roblox.Vector3

local STEP = 0.04
local PASSES = 4

local Tidy = {}

-- Portal pads and their backing, run walls and glass that breaks stay exactly as built. what can break (R1, R1t) is held together by touching.
local function kept(part: any): boolean
	if part.ClassName ~= "Part" or part.Shape.Name ~= "Block" then
		return true
	end
	if
		part:HasTag("PortalSurface")
		or part:HasTag("WallRun")
		or part.Name == "Run"
		or part.Name == "pad backing"
	then
		return true
	end
	if string.find(part.Name, "breakable") then
		return true
	end
	local above = part.Parent
	while above do
		local name = above.Name
		if
			string.match(name, "^P%d+t?$")
			or string.match(name, "^P%d+t? ")
			or string.match(name, "^R1t?/")
			or string.match(name, "^break ")
		then
			return true
		end
		above = above.Parent
	end
	return false
end

-- Moves the face of `part` that points along (x, y, z) by `by` studs, outwards if positive. False if it cannot.
local function push(part: any, n: { number }, by: number): boolean
	local cf, size = part.CFrame, part.Size
	for _, axis in { { cf.RightVector, "X" }, { cf.UpVector, "Y" }, { -cf.LookVector, "Z" } } do
		local v, name = axis[1] :: any, axis[2] :: string
		local dot = v.X * n[1] + v.Y * n[2] + v.Z * n[3]
		if math.abs(dot) > 0.999 then
			local long = (size :: any)[name]
			if long + by < 0.02 then
				return false
			end
			local x = if name == "X" then long + by else size.X
			local y = if name == "Y" then long + by else size.Y
			local z = if name == "Z" then long + by else size.Z
			part.Size = V3.new(x, y, z)
			part.CFrame = cf + v * (math.sign(dot) * by / 2)
			return true
		end
	end
	return false
end

local function face(p: Clip.P, n: { number }): number
	local dims = { p.hx, p.hy, p.hz }
	local axes = { p.r, p.u, p.b }
	for i, a in axes do
		if math.abs(a[1] * n[1] + a[2] * n[2] + a[3] * n[3]) > 0.999 then
			return 4 * dims[i % 3 + 1] * dims[(i + 1) % 3 + 1]
		end
	end
	return math.huge
end

-- `models`: every team's model, for what is seen; only parts inside `write` are changed. Returns the faces moved.
function Tidy.run(models: { any }, write: { any }): number
	local moved = 0
	for _ = 1, PASSES do
		local parts: { Clip.P } = {}
		local from: { [Clip.P]: any } = {}
		for _, model in models do
			for _, item in model:GetDescendants() do
				if item:IsA("BasePart") then
					local p = Clip.of(item, model.Name)
					table.insert(parts, p)
					for _, mine in write do
						if mine == model then
							from[p] = item
						end
					end
				end
			end
		end
		local done: { [any]: { [string]: boolean } } = {}
		local now = 0
		Clip.flicker(parts, function(a, b, n)
			if face(b, n) < face(a, n) then
				a, b = b, a
			end
			local key = `{n[1]} {n[2]} {n[3]}`
			local small, big = from[a], from[b]
			local function once(item: any, by: number): boolean
				done[item] = done[item] or {}
				if done[item][key] then
					return true
				end
				if push(item, n, by) then
					done[item][key] = true
					now += 1
					return true
				end
				return false
			end
			if done[small] and done[small][key] or done[big] and done[big][key] then
				return
			end
			-- A pad stays the face one sees, and nothing solid may come proud of a run wall: there the other part steps
			-- back.
			for _, pair in { { small, big }, { big, small } } do
				local this, that = pair[1], pair[2]
				if
					this
					and that
					and (
						that:HasTag("PortalSurface")
						or this.CanCollide and (that:HasTag("WallRun") or that.Name == "Run")
					)
				then
					if not kept(this) then
						once(this, -STEP)
					end
					return
				end
			end
			if small and not kept(small) and once(small, STEP) then
				return
			end
			if big and not kept(big) then
				once(big, -STEP)
			end
		end)
		moved += now
		if now == 0 then
			break
		end
	end
	return moved
end

return Tidy
