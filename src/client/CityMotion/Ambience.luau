--!strict
-- Slow changes of the whole place: gusts of wind (steam and clouds feel it), drifting clouds, lamps below that breathe.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CityMotion"))

local Ambience = {}

local waited, nextLamp = 0, 1
local lamps: { Light } = {}
local bases: { [Light]: number } = setmetatable({}, { __mode = "k" }) :: any

local function add(item: Instance)
	if item:IsA("Light") and item:FindFirstAncestor("Under") and not item:FindFirstAncestor("Moving") then
		bases[item] = bases[item] or item.Brightness
		if not table.find(lamps, item) then
			table.insert(lamps, item)
		end
	end
end

local function remove(item: Instance)
	local at = item:IsA("Light") and table.find(lamps, item)
	if at then
		table.remove(lamps, at)
	end
end

function Ambience.start()
	local function watch(city: Instance)
		city.DescendantAdded:Connect(add)
		city.DescendantRemoving:Connect(remove)
		for _, item in city:GetDescendants() do
			add(item)
		end
	end
	local city = Workspace:FindFirstChild("City")
	if city then
		watch(city)
	end
end

function Ambience.step(step: number)
	waited += step
	if waited < 1 / Config.ambience.rate then
		return
	end
	waited = 0
	local t = Workspace:GetServerTimeNow() % 86400
	local set = Config.ambience

	local gust = math.sin(t / set.gustSeconds * 2 * math.pi) * 0.6 + math.sin(t / 7.3) * 0.4
	Workspace.GlobalWind = Vector3.new(set.wind * (0.7 + 0.5 * gust), 0, set.wind * 0.35 * math.sin(t / 19))
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds.Cover = set.cover + set.coverSwing * math.sin(t / set.cloudSeconds * 2 * math.pi)
	end
	-- The sun moves a few minutes to and fro, so that shadows creep.
	Lighting.ClockTime = set.clock + set.clockSwing * math.sin(t / set.sunSeconds * 2 * math.pi)

	local count = #lamps
	for _ = 1, math.min(count, set.lampsPerUpdate) do
		if nextLamp > count then
			nextLamp = 1
		end
		local lamp = lamps[nextLamp]
		if lamp.Parent then
			local wave = math.sin(t * 2 * math.pi / set.breathSeconds + nextLamp * 2.4)
			lamp.Brightness = bases[lamp] * (1 + set.breath * wave)
		end
		nextLamp += 1
	end
end

return Ambience
