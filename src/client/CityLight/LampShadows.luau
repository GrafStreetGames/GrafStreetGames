--!strict
-- Shadows for the lamps near the camera only, as many as the graphics setting carries (Config/CityLight).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityLightMath = require(Shared:WaitForChild("CityLightMath"))
local Config = require(Shared:WaitForChild("Config"):WaitForChild("CityLight"))

local rule = Config.shadows
local Settings = UserSettings():GetService("UserGameSettings")

local LampShadows = {}
local lamps: { [Light]: true } = {}
local waited = 0
local atOnce = table.clone(rule.rule)
atOnce.switches = math.huge

local function add(item: Instance)
	-- Lamps on things that move never cast: their shadows would be worked out again every frame.
	if
		item:IsA("Light")
		and not item:FindFirstAncestor("Moving")
		and (item.Shadows or ((item :: any).Range :: number) >= rule.range)
	then
		lamps[item] = true
	end
end

function LampShadows.start(city: Instance)
	city.DescendantAdded:Connect(add)
	city.DescendantRemoving:Connect(function(item)
		if item:IsA("Light") then
			lamps[item] = nil
		end
	end)
	for _, item in city:GetDescendants() do
		add(item)
	end
end

local function place(light: Light): Vector3?
	local parent = light.Parent
	if parent and parent:IsA("BasePart") then
		return parent.Position
	elseif parent and parent:IsA("Attachment") then
		return parent.WorldPosition
	end
	return nil
end

-- `jumped`: the camera is somewhere else at once, so all the lamps there switch in this frame.
function LampShadows.step(step: number, camera: Camera, jumped: boolean)
	waited = if jumped then rule.every else waited + step
	if waited < rule.every then
		return
	end
	waited = 0
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	local found: { CityLightMath.Lamp } = {}
	local lights: { Light } = {}
	local count = 0
	for light in lamps do
		local at = if light.Enabled then place(light) else nil
		if at then
			local offset = at - eye
			local distance = offset.Magnitude
			local rank = if offset:Dot(look) > 0 then distance - rule.ahead else distance
			table.insert(found, { rank = rank, distance = distance, lit = light.Shadows })
			table.insert(lights, light)
			count += if light.Shadows then 1 else 0
		end
	end
	local budget = rule.budget[CityLightMath.tier(Settings.SavedQualityLevel.Value)]
	local on, off = CityLightMath.shadows(found, budget, if jumped then atOnce else rule.rule)
	for _, index in off do
		lights[index].Shadows = false
		count -= 1
	end
	for _, index in on do
		lights[index].Shadows = true
		count += 1
	end
	script:SetAttribute("Casting", count)
end

return LampShadows
