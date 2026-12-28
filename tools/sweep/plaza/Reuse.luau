--!strict
-- Today's middle block, roof, inner ring, sunken floor and under layer, out of the baked City.
local fs = require("@lune/fs")
local r = require("@lune/roblox")

local function radius(x: number, z: number): number
	return math.sqrt(x * x + z * z)
end

-- How far out the under layer reaches: just into the closing wall (radius 310 to 314).
local UNDER = 312
local STRIP = 8 -- width of the strips a slab is cut into along the round edge

local function upright(cf: any): boolean
	local x, y = cf.RightVector, cf.UpVector
	return math.abs(y.Y) > 0.999 and (math.abs(x.X) > 0.999 or math.abs(x.Z) > 0.999)
end

-- A slab of the under layer whose middle lies outside the round edge: the part of it inside stays. Returns whether
-- `part` itself stays; otherwise its pieces have been put beside it.
local function trim(part: any): boolean
	local cf, size = part.CFrame, part.Size
	local at = cf.Position
	if not upright(cf) then
		return radius(at.X, at.Z) <= 300
	end
	local turned = math.abs(cf.RightVector.Z) > 0.5
	local hx, hz = (if turned then size.Z else size.X) / 2, (if turned then size.X else size.Z) / 2
	if radius(math.abs(at.X) + hx, math.abs(at.Z) + hz) <= UNDER then
		return true
	end
	local x = at.X - hx
	while x < at.X + hx - 0.01 do
		local to = math.min(x + STRIP, at.X + hx)
		local near = if x > 0 then x elseif to < 0 then -to else 0
		if near < UNDER then
			local reach = math.sqrt(UNDER * UNDER - near * near)
			local z0, z1 = math.max(at.Z - hz, -reach), math.min(at.Z + hz, reach)
			if z1 - z0 > 0.5 then
				local piece = part:Clone()
				piece.Size = if turned
					then r.Vector3.new(z1 - z0, size.Y, to - x)
					else r.Vector3.new(to - x, size.Y, z1 - z0)
				piece.CFrame = cf + r.Vector3.new((x + to) / 2 - at.X, 0, (z0 + z1) / 2 - at.Z)
				piece.Parent = part.Parent
			end
		end
		x = to
	end
	return false
end

-- Returns whether anything of the folder was taken away. A neon sign that the edge reaches goes whole: one with
-- parts missing would be a fragment on screen, and would stay dark for good after a round.
local function strip(folder: any, keep: (part: any) -> boolean): boolean
	local lost = false
	for _, item in folder:GetChildren() do
		if item:IsA("BasePart") then
			if not keep(item) then
				item:Destroy()
				lost = true
			end
		else
			local cut = strip(item, keep)
			if cut and item:HasTag("SignCircuit") or #item:GetChildren() == 0 and item.Name ~= "Drones" then
				item:Destroy()
				cut = true
			end
			lost = lost or cut
		end
	end
	return lost
end

-- The old rail round the inner ring runs across the mouths of the four new bridges (45, 135, 225 and 315 degrees),
-- where it caught whoever walked through. Each piece of it is cut back to what lies outside the bridge.
local MOUTH = 5 -- half the width of the opening

local function openMouths(city: any)
	for _, part in city:GetDescendants() do
		if not part:IsA("BasePart") or part.Parent.Name ~= "Rails" then
			continue
		end
		local cf, size = part.CFrame, part.Size
		local at = cf.Position
		if at.Y < 36 or at.Y > 41 or math.abs(radius(at.X, at.Z) - 62) > 4 then
			continue
		end
		for _, degrees in { 45, 135, 225, 315 } do
			local a = math.rad(degrees)
			local out = r.Vector3.new(math.cos(a), 0, math.sin(a))
			local across = r.Vector3.new(-math.sin(a), 0, math.cos(a))
			-- The piece's long side is its local x or z.
			local long = if size.X > size.Z then cf.RightVector else cf.LookVector
			local length = math.max(size.X, size.Z)
			local middle, rate = at:Dot(across), long:Dot(across)
			if at:Dot(out) < 0 or math.abs(middle) - math.abs(rate) * length / 2 >= MOUTH then
				continue
			end
			-- Keep the run from the mouth's side to the far end.
			local side = if middle >= 0 then 1 else -1
			local cut = (side * MOUTH - middle) / rate
			local from, to = -length / 2, length / 2
			if side * rate > 0 then
				from = math.max(from, cut)
			else
				to = math.min(to, cut)
			end
			if to - from < 0.3 then
				part:Destroy()
			else
				part.Size = if size.X > size.Z
					then r.Vector3.new(to - from, size.Y, size.Z)
					else r.Vector3.new(size.X, size.Y, to - from)
				part.CFrame = cf + long * ((from + to) / 2)
			end
			break
		end
	end
end

-- The old end walls of the rifts stop about 2 studs short of the last piece of the parapet beside them, a slot one can
-- fall through. Each grows by CLOSE towards that piece.
local CLOSE = 2.4
-- The longer walls end at the foot of a street stair, where one walked from the second stud of the stair onto their top
-- and from there off the parapet into the rift. Higher by this, they take a jump.
local RAISE = 1.2

local function closeRifts(city: any)
	for _, part in city:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "rift edge" and math.abs(part.Size.X - 30) < 0.1 then
			local at = part.CFrame.Position
			local a = math.atan2(at.Z, at.X)
			-- The parapet goes on at smaller angles from the walls at 34 and 214 degrees, at larger ones from the others.
			local side = if math.round(math.deg(a)) % 180 == 34 then -1 else 1
			local along = r.Vector3.new(-math.sin(a), 0, math.cos(a)) * side
			part.Size = part.Size + r.Vector3.new(0, RAISE, CLOSE)
			part.CFrame += along * (CLOSE / 2) + r.Vector3.new(0, RAISE / 2, 0)
		end
	end
end

-- Today's middle block, roof, inner ring, sunken floor and under layer, out of the baked City.
return function(k: any)
	local city = r.deserializeModel(fs.readFile("assets/maps/City.rbxm"))[1] :: any
	-- The crossing shuttles and the drones fly on old paths; only the loop shuttle round the middle stays.
	local motion = city:FindFirstChild("Motion")
	if motion then
		for _, model in motion:GetChildren() do
			for _, item in model:GetDescendants() do
				if item:IsA("BasePart") then
					local at = item.CFrame.Position
					if radius(at.X, at.Z) > 108 then
						model:Destroy()
						break
					end
				end
			end
		end
	end
	for _, name in { "PortalGates", "WallRuns", "Labels", "Bases" } do
		local folder = city.Play:FindFirstChild(name)
		if folder then
			folder:Destroy()
		end
	end
	-- The four tower lifts went with their towers: what stayed of them under the ground has no car to run.
	local lifts = {}
	for _, item in city:GetDescendants() do
		if item:HasTag("Lift") then
			table.insert(lifts, item)
		end
	end
	for _, model in lifts do
		model:Destroy()
	end
	strip(city, function(part: any): boolean
		if part:IsA("SpawnLocation") or part:HasTag("PortalWall") or part:HasTag("WallRun") then
			return false
		end
		local at, size, cf = part.CFrame.Position, part.Size, part.CFrame
		local half = math.abs(cf.RightVector.Y) * size.X / 2
			+ math.abs(cf.UpVector.Y) * size.Y / 2
			+ math.abs(cf.LookVector.Y) * size.Z / 2
		local far = radius(at.X, at.Z)
		if far <= 86 then
			return true
		end
		-- The old ground out here is made of square cells that reach into the new round paving: it lies a hair lower,
		-- so that the paving shows where the two overlap.
		if far > 84 and math.abs(at.Y + half - 28) < 0.04 then
			part.CFrame = cf + r.Vector3.new(0, -0.03, 0)
		end
		if far <= 108 then
			-- Nothing that stands on the old rim path.
			return at.Y - half < 27.9 and at.Y + half <= 28.02
		end
		if at.Y >= 26 or at.Y + half > 28.5 then
			return false
		end
		return far <= 300 or trim(part)
	end)
	openMouths(city)
	closeRifts(city)
	for _, child in city:GetChildren() do
		child.Parent = k.unit
	end
end
