--!strict
-- Today's middle block, roof, inner ring, sunken floor and under layer, out of the baked City.
local fs = require("@lune/fs")
local r = require("@lune/roblox")

local function radius(x: number, z: number): number
	return math.sqrt(x * x + z * z)
end

local function strip(folder: any, keep: (part: any) -> boolean)
	for _, item in folder:GetChildren() do
		if item:IsA("BasePart") then
			if not keep(item) then
				item:Destroy()
			end
		else
			strip(item, keep)
			if #item:GetChildren() == 0 and item.Name ~= "Drones" then
				item:Destroy()
			end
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
		return far <= 300 and at.Y < 26 and at.Y + half <= 28.5
	end)
	for _, child in city:GetChildren() do
		child.Parent = k.unit
	end
end
