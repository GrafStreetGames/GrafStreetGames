--!strict
-- Brings what a see-through view shows close to the real scene. A ViewportFrame has one ambient colour and one sun:
-- no lamps, no fog, no sky, no shadows. So the light of lamps, and the haze, are mixed into the copies' colours.

local Lighting = game:GetService("Lighting")

local PortalView = require(game:GetService("ReplicatedStorage").Shared.Config.PortalView)

-- A light, as it is remembered while a view is built.
export type Lamp = { position: Vector3, facing: Vector3?, range: number, light: Vector3 }

local ViewLighting = {}

-- Light adds up in linear terms. Colours are their square root, which is what ViewportFrames measured closest to.
local function linear(color: Color3): Vector3
	return Vector3.new(color.R ^ 2, color.G ^ 2, color.B ^ 2)
end
local function toColor(light: Vector3): Color3
	return Color3.new(math.min(1, light.X ^ 0.5), math.min(1, light.Y ^ 0.5), math.min(1, light.Z ^ 0.5))
end

local function hasFog(): boolean
	return Lighting.FogEnd < 10000
end

local function ambient(): Vector3
	return linear(Lighting.OutdoorAmbient) + Vector3.one * PortalView.FillLight * Lighting.Brightness
end

-- The view's own ambient light, a plain grey. Colours can only be darkened below it, so it is as bright as the scene's
-- light or haze, whichever is more.
local function level(): number
	local light = ambient()
	local most = math.max(light.X, light.Y, light.Z)
	if hasFog() then
		local fog = linear(Lighting.FogColor)
		most = math.max(most, fog.X, fog.Y, fog.Z)
	end
	return math.min(1, most)
end

-- How much of the haze lies over something this far away.
local function haze(distance: number): number
	if not hasFog() then
		return 0
	end
	return math.clamp((distance - Lighting.FogStart) / (Lighting.FogEnd - Lighting.FogStart), 0, 1)
end

function ViewLighting.apply(viewport: ViewportFrame)
	local sun = Lighting:GetSunDirection()
	viewport.LightDirection = if sun.Y > 0 then -sun else -Lighting:GetMoonDirection()
	viewport.LightColor = toColor(Vector3.one * PortalView.SunLight * Lighting.Brightness)
	viewport.Ambient = toColor(Vector3.one * level())
	viewport.BackgroundColor3 = if hasFog() then Lighting.FogColor else PortalView.SkyColor
end

-- The haze between the eye and the opening, which lies over the whole view.
function ViewLighting.veil(distance: number): (Color3, number)
	return Lighting.FogColor, haze(distance)
end

-- The lamps that can matter to a view out of this exit, nearest first.
function ViewLighting.lampsNear(lights: { [Light]: true }, exit: CFrame): { Lamp }
	type Found = { lamp: Lamp, distance: number }
	local found: { Found } = {}
	for light in lights do
		local parent = light.Parent
		if not light.Enabled or not parent then
			continue
		end
		local at = if parent:IsA("BasePart")
			then parent.CFrame
			elseif parent:IsA("Attachment") then parent.WorldCFrame
			else nil
		local distance = if at then (at.Position - exit.Position).Magnitude else math.huge
		if at and distance < PortalView.LampDistance then
			local face: any = if light:IsA("SurfaceLight") or light:IsA("SpotLight") then light.Face else nil
			table.insert(found, {
				distance = distance,
				lamp = {
					position = at.Position,
					facing = if face then at:VectorToWorldSpace(Vector3.fromNormalId(face)) else nil,
					range = (light :: any).Range,
					light = linear(light.Color) * light.Brightness * PortalView.LampLight,
				},
			})
		end
	end
	table.sort(found, function(a: Found, b: Found)
		return a.distance < b.distance
	end)
	local lamps: { Lamp } = {}
	for index = 1, math.min(#found, PortalView.MaxLamps) do
		lamps[index] = found[index].lamp
	end
	return lamps
end

-- The colour a copy needs to look like its source does in the scene, seen from `eye`.
-- ponytail: one colour per part, so a lamp lights a whole wall evenly and shines through walls. Set when copied:
-- lamps that move or flicker need a new bake.
function ViewLighting.bake(part: BasePart, lamps: { Lamp }, eye: Vector3): Color3
	local color = linear(part.Color)
	local position, size = part.Position, part.Size
	local hazy = haze((position - eye).Magnitude)
	local base = level()
	if part.Material == Enum.Material.Neon then
		base = 1 -- shines by itself
	else
		local light = ambient()
		local reach = size.Magnitude / 2
		for _, lamp in lamps do
			local offset = position - lamp.position
			local distance = math.max(0, offset.Magnitude - reach * 0.3)
			if distance < lamp.range and (not lamp.facing or offset:Dot(lamp.facing) > 0) then
				-- A lamp only lights a patch of something large.
				local share = lamp.range / (lamp.range + reach * 2)
				local strength = (1 - distance / lamp.range) ^ 2 * share
				light += lamp.light * strength
			end
		end
		color *= light
	end
	if hazy > 0 then
		color = color:Lerp(linear(Lighting.FogColor), hazy)
	end
	return toColor(color / base)
end

return ViewLighting
