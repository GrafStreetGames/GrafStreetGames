--!strict
-- Real light from things that only look lit: the lamp in a shop room, and lit windows and signs on the under layer.
-- A small pool of soft lights without shadows goes to the nearest ones around the camera, spread apart, and fades.
-- The pool lives in our own folder, so nothing else drives or remembers these lights.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RainParts = require("../Ambient/RainParts")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityLightMath = require(Shared:WaitForChild("CityLightMath"))
local Config = require(Shared:WaitForChild("Config"):WaitForChild("CityLight"))

local rule = Config.spill

type Kind = "shop" | "glow" | "sign"
type Slot = { part: Part, light: PointLight, source: BasePart?, strength: number }

local Spill = {}

local sources: { [BasePart]: Kind } = {}
local slots: { Slot } = {}
local waited = math.huge

local function kindOf(item: Instance): Kind?
	if not item:IsA("BasePart") then
		return nil
	end
	if item.Name == "shop lamp" then
		return "shop"
	end
	-- The board of a sign stands for all its thin tubes, which are too small to be found by their size.
	if item:HasTag("GlowSource") then
		return if item.Position.Y <= rule.below then "sign" else nil
	end
	if item.Material ~= Enum.Material.Neon or item.Transparency > 0.5 or item.Position.Y > rule.below then
		return nil
	end
	local size = item.Size
	local thin = math.min(size.X, size.Y, size.Z)
	local long = math.max(size.X, size.Y, size.Z)
	local middle = size.X + size.Y + size.Z - thin - long
	if long * middle < rule.area then
		return nil
	end
	return "glow"
end

function Spill.start(city: Instance, folder: Instance)
	local function add(item: Instance)
		local kind = kindOf(item)
		if kind then
			sources[item :: BasePart] = kind
		end
	end
	city.DescendantAdded:Connect(add)
	city.DescendantRemoving:Connect(function(item: Instance)
		sources[item :: BasePart] = nil
	end)
	for _, item in city:GetDescendants() do
		add(item)
	end
	for _ = 1, rule.count[#rule.count] do
		local part = RainParts.ghost("Spill", Vector3.one * 0.2)
		local light = Instance.new("PointLight")
		light.Shadows = false
		light.Enabled = false
		light.Parent = part
		part.Parent = folder
		table.insert(slots, { part = part, light = light, source = nil, strength = 0 })
	end
end

local function outsideViolet(color: Color3): Color3
	local hue, saturation, value = color:ToHSV()
	return Color3.fromHSV(CityLightMath.noVioletHue(hue, saturation), saturation, value)
end

-- A sign that was shot out has no glowing tube left.
local function lit(board: BasePart): boolean
	local circuit = board.Parent
	if circuit then
		for _, item in circuit:GetChildren() do
			if item:IsA("BasePart") and item.Material == Enum.Material.Neon and item.Transparency < 0.5 then
				return true
			end
		end
	end
	return false
end

local function choose(camera: Camera, most: number)
	local eye = camera.CFrame.Position
	local look = camera.CFrame.LookVector
	type Near = { part: BasePart, rank: number }
	local near: { Near } = {}
	for part, kind in sources do
		-- A sign that was shot out is no longer neon.
		if kind == "glow" and part.Material ~= Enum.Material.Neon then
			continue
		end
		if kind == "sign" and not lit(part) then
			continue
		end
		local to = part.Position - eye
		local distance = to.Magnitude
		if distance < rule.radius then
			local rank = distance - (if to:Dot(look) > 0 then rule.ahead else 0)
			table.insert(near, { part = part, rank = rank })
		end
	end
	table.sort(near, function(a: Near, b: Near)
		return a.rank < b.rank
	end)
	local chosen: { BasePart } = {}
	local wanted: { [BasePart]: true } = {}
	for _, each in near do
		if #chosen >= most then
			break
		end
		local apart = true
		for _, other in chosen do
			apart = apart and (other.Position - each.part.Position).Magnitude >= rule.apart
		end
		if apart then
			table.insert(chosen, each.part)
			wanted[each.part] = true
		end
	end

	local held: { [BasePart]: true } = {}
	for _, slot in slots do
		if slot.source and wanted[slot.source] then
			held[slot.source] = true
		end
	end
	for _, part in chosen do
		if held[part] then
			continue
		end
		for _, slot in slots do
			if not slot.source then
				local shop = sources[part] == "shop"
				local look_ = if shop then rule.shop else rule.glow
				slot.source = part
				slot.part.Position = part.Position - Vector3.new(0, look_.drop, 0)
				if sources[part] == "sign" then
					local size = part.Size
					local out = if size.X < size.Z then part.CFrame.RightVector else part.CFrame.LookVector
					if out:Dot(eye - part.Position) < 0 then
						out = -out
					end
					slot.part.Position += out * 2
				end
				local hue = part:GetAttribute("SpillColor")
				slot.light.Color = if shop
					then rule.shop.color
					else outsideViolet(if typeof(hue) == "Color3" then hue else part.Color)
				-- These lights have no shadows and pass through floors: under the city they stop short of the
				-- streets above, and a shop lamp is kept to its room.
				slot.light.Range = if shop
					then rule.shop.range
					else math.clamp(rule.ceiling - part.Position.Y, rule.least, rule.glow.range)
				break
			end
		end
	end
	return wanted
end

local wanted: { [BasePart]: true } = {}

-- `tier` is the graphics tier. `jumped`: the camera is somewhere else at once, so the lights are too, without a fade.
function Spill.step(step: number, camera: Camera, tier: number, jumped: boolean)
	if jumped then
		waited = rule.every
		for _, slot in slots do
			slot.source, slot.strength, slot.light.Enabled = nil, 0, false
		end
	end
	waited += step
	if waited >= rule.every then
		waited = 0
		wanted = choose(camera, rule.count[tier])
	end
	local change = if jumped then 1 else step / rule.fade
	for _, slot in slots do
		local source = slot.source
		if not source then
			continue
		end
		local on = wanted[source] and sources[source] ~= nil
		slot.strength = math.clamp(slot.strength + (if on then change else -change), 0, 1)
		local look = if sources[source] == "shop" then rule.shop else rule.glow
		slot.light.Brightness = look.brightness * slot.strength
		slot.light.Enabled = slot.strength > 0
		if not on and slot.strength <= 0 then
			slot.source = nil
		end
	end
end

return Spill
