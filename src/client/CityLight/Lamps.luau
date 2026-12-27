--!strict
-- Warms the under layer's cool lamps in play: the light, its lens and its cone of light. The new strength is also
-- written as the attribute CityLightBrightness, which CityMotion/Ambience breathes around.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CityLight"))

local rule = Config.lamps

local Lamps = {}

local function isCyan(color: Color3): boolean
	return color.R < 0.5 and color.G > 0.6 and color.B > 0.6
end

local function isCold(color: Color3): boolean
	return color.R > 0.7 and color.G > 0.8 and color.B > 0.9
end

local function warm(item: Instance)
	local lens = item.Parent
	if not lens or not lens:IsA("BasePart") or not item:FindFirstAncestor("Under") then
		return
	end
	if item:IsA("Light") and item:GetAttribute("CityLightBrightness") == nil then
		local dim = if isCyan(item.Color)
			then rule.cyan.dim
			elseif isCold(item.Color) then rule.cold.dim
			else nil
		if not dim then
			return
		end
		if isCold(item.Color) then
			item.Color = rule.cold.light
			lens.Color = rule.cold.lens
			for _, beam in lens:GetChildren() do
				if beam:IsA("Beam") then
					beam.Color = ColorSequence.new(rule.cold.light)
				end
			end
		end
		item.Brightness *= dim
		item:SetAttribute("CityLightBrightness", item.Brightness)
	elseif item:IsA("Beam") and isCold(item.Color.Keypoints[1].Value) then
		-- A cone that arrives after its light.
		item.Color = ColorSequence.new(rule.cold.light)
	end
end

function Lamps.start(city: Instance)
	city.DescendantAdded:Connect(warm)
	for _, item in city:GetDescendants() do
		warm(item)
	end
end

return Lamps
