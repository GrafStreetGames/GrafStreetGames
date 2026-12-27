--!strict
-- One glowing piece of a sign: a voxel tube, a light, or the sheet of light on the wall. Remembers how it was
-- built, dims it, turns it into dead glass and brings it back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Signs"))
local Names = require(Shared:WaitForChild("Signs"):WaitForChild("Names"))

export type Glow = {
	item: Instance,
	stroke: number,
	page: number, -- which picture of a screen this pixel belongs to
	pages: number,
	dead: boolean,
	color: Color3?,
	material: Enum.Material?,
	brightness: number,
	panes: { [Frame]: number }?, -- how clear the panes of a wall sheet were built
}

local function rgb(colour: { number }): Color3
	return Color3.fromRGB(colour[1], colour[2], colour[3])
end

local UNLIT = rgb(Config.unlitTube)
local DEAD_TUBE = rgb(Config.deadGlass)

local Glow = {}

function Glow.new(item: Instance): Glow
	local glow: Glow = {
		item = item,
		stroke = (item:GetAttribute(Names.stroke) :: number?) or 0,
		page = (item:GetAttribute(Names.page) :: number?) or 1,
		pages = (item:GetAttribute(Names.pages) :: number?) or 1,
		dead = false,
		brightness = 0,
	}
	if item:IsA("BasePart") then
		glow.color, glow.material = item.Color, item.Material
	elseif item:IsA("SurfaceGui") then
		local panes: { [Frame]: number } = {}
		for _, child in item:GetChildren() do
			if child:IsA("Frame") then
				panes[child] = child.BackgroundTransparency
			end
		end
		glow.panes = panes
	elseif item:IsA("Light") then
		glow.brightness = item.Brightness
	end
	return glow
end

-- Returns how many properties it changed.
function Glow.level(glow: Glow, level: number): number
	local item = glow.item
	if item:IsA("BasePart") then
		local color = glow.color :: Color3
		item.Color = if level >= 1 then color else UNLIT:Lerp(color, level)
		return 1
	elseif item:IsA("SurfaceGui") then
		-- Light on a wall must fade, not turn black.
		item.Enabled = level > 0
		local writes = 1
		for pane, clear in glow.panes or {} do
			pane.BackgroundTransparency = 1 - (1 - clear) * level
			writes += 1
		end
		return writes
	elseif item:IsA("Light") then
		item.Brightness = glow.brightness * level
		return 1
	end
	return 0
end

-- Shows the pixel if its picture is on. Returns how many properties it changed.
function Glow.show(glow: Glow, page: number): number
	local item = glow.item
	local clear = if glow.page == page then 0 else 1
	if item:IsA("BasePart") and item.Transparency ~= clear then
		item.Transparency = clear
		return 1
	end
	return 0
end

function Glow.kill(glow: Glow)
	if glow.dead then
		return
	end
	glow.dead = true
	local item = glow.item
	if item:IsA("BasePart") then
		item.Material = Enum.Material.Glass
		item.Color = DEAD_TUBE
	elseif item:IsA("SurfaceGui") or item:IsA("Light") then
		(item :: any).Enabled = false
	end
end

-- Back to the built look, at full light.
function Glow.restore(glow: Glow)
	Glow.level(glow, 1)
	if not glow.dead then
		return
	end
	glow.dead = false
	local item = glow.item
	if item:IsA("BasePart") then
		item.Material = glow.material :: Enum.Material
	elseif item:IsA("SurfaceGui") or item:IsA("Light") then
		(item :: any).Enabled = true
	end
end

return Glow
