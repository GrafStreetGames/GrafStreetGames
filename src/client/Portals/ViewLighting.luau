--!strict
-- Brings a ViewportFrame's lighting close to the scene's. Both add ambient and sun in linear light, but a
-- ViewportFrame has no shadows, no local lights and none of the soft light Roblox adds opposite the sun.

local Lighting = game:GetService("Lighting")

local PortalView = require(game:GetService("ReplicatedStorage").Shared.Config.PortalView)

local ViewLighting = {}

local GAMMA = 2 -- what ViewportFrames measured closest to

local function add(color: Color3, light: number): Color3
	local function channel(value: number): number
		return math.min(1, (value ^ GAMMA + light) ^ (1 / GAMMA))
	end
	return Color3.new(channel(color.R), channel(color.G), channel(color.B))
end

function ViewLighting.apply(viewport: ViewportFrame)
	local sun = Lighting:GetSunDirection()
	viewport.LightDirection = if sun.Y > 0 then -sun else -Lighting:GetMoonDirection()
	viewport.LightColor = add(Color3.new(), PortalView.SunLight * Lighting.Brightness)
	viewport.Ambient = add(Lighting.OutdoorAmbient, PortalView.FillLight * Lighting.Brightness)
	viewport.BackgroundColor3 = PortalView.SkyColor
end

return ViewLighting
