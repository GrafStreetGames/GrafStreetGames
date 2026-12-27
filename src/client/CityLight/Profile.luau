--!strict
-- The look between the two of Config/CityLight, by height. The camera's is written to the place; a portal view asks
-- for the one at its exit.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityLightMath = require(Shared:WaitForChild("CityLightMath"))
local Config = require(Shared:WaitForChild("Config"):WaitForChild("CityLight"))

local Profile = {}

local function mix(a: any, b: any, w: number): any
	if type(a) == "number" then
		return a + (b - a) * w
	end
	return (a :: Color3):Lerp(b, w)
end

-- 0 is the under layer, 1 is the day above.
function Profile.blend(y: number): number
	return CityLightMath.smoothstep(y, Config.blend.from, Config.blend.to)
end

function Profile.mixed(w: number): { [string]: { [string]: any } }
	local look = {}
	for group, values in Config.day do
		local mixed = {}
		for name, day in values do
			mixed[name] = mix(Config.under[group][name], day, w)
		end
		look[group] = mixed
	end
	return look
end

-- The look at a place in the city, or nil where the city is not: then Lighting itself is the look.
-- A view asks once per part, nearly always for the same place, so the last one is kept.
local lastW, lastLook = -1, nil :: any
function Profile.at(position: Vector3): { [string]: { [string]: any } }?
	if not Workspace:FindFirstChild("City") then
		return nil
	end
	local w = Profile.blend(position.Y)
	if w ~= lastW then
		lastW, lastLook = w, Profile.mixed(w)
	end
	return lastLook
end

local function find(parent: Instance, class: string): any
	local found = parent:FindFirstChildOfClass(class)
	if not found then
		found = Instance.new(class) :: any
		found.Parent = parent
	end
	return found
end

function Profile.write(w: number)
	for group, values in Profile.mixed(w) do
		local target: any
		if group == "lighting" then
			target = Lighting
		elseif group == "Clouds" then
			target = find(Workspace.Terrain, group)
		elseif group ~= "portal" then
			target = find(Lighting, group)
		end
		if target then
			for name, value in values do
				target[name] = value
			end
		end
	end
end

return Profile
