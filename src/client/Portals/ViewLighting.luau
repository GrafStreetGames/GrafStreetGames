--!strict
-- Brings what a see-through view shows close to the real scene. A ViewportFrame has one ambient colour and one sun:
-- no lamps, no fog, no sky, no shadows. So the light of lamps, and the haze, are mixed into the copies' colours.

local Lighting = game:GetService("Lighting")

local PortalView = require(game:GetService("ReplicatedStorage").Shared.Config.PortalView)
local Profile = require(script.Parent.Parent.CityLight.Profile)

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

-- The light of a place: the city's look at that height, or where there is no city, what Lighting holds.
type Look = {
	outdoor: Color3,
	brightness: number,
	sun: Color3,
	fogColor: Color3,
	fogStart: number,
	fogEnd: number,
}

local function lookAt(position: Vector3): Look
	local city = Profile.at(position)
	local lighting: any = if city then city.lighting else Lighting
	return {
		outdoor = lighting.OutdoorAmbient,
		-- The city's real Brightness would clip a view's one sun, so its looks name their own.
		brightness = if city then city.portal.brightness else Lighting.Brightness,
		sun = if city then city.portal.sun else Color3.new(1, 1, 1),
		fogColor = lighting.FogColor,
		fogStart = lighting.FogStart,
		fogEnd = lighting.FogEnd,
	}
end

local function hasFog(look: Look): boolean
	return look.fogEnd < 10000
end

local function ambient(look: Look): Vector3
	return linear(look.outdoor) + Vector3.one * PortalView.FillLight * look.brightness
end

-- The view's own ambient light, a plain grey. Colours can only be darkened below it, so it is as bright as the scene's
-- light or haze, whichever is more.
local function level(look: Look): number
	local light = ambient(look)
	local most = math.max(light.X, light.Y, light.Z)
	if hasFog(look) then
		local fog = linear(look.fogColor)
		most = math.max(most, fog.X, fog.Y, fog.Z)
	end
	return math.min(1, most)
end

-- How much of the haze lies over something this far away.
local function haze(look: Look, distance: number): number
	if not hasFog(look) then
		return 0
	end
	return math.clamp((distance - look.fogStart) / (look.fogEnd - look.fogStart), 0, 1)
end

function ViewLighting.apply(viewport: ViewportFrame, exit: Vector3)
	local look = lookAt(exit)
	local sun = Lighting:GetSunDirection()
	viewport.LightDirection = if sun.Y > 0 then -sun else -Lighting:GetMoonDirection()
	local strength = toColor(Vector3.one * PortalView.SunLight * look.brightness)
	viewport.LightColor =
		Color3.new(strength.R * look.sun.R, strength.G * look.sun.G, strength.B * look.sun.B)
	viewport.Ambient = toColor(Vector3.one * level(look))
	viewport.BackgroundColor3 = if hasFog(look) then look.fogColor else PortalView.SkyColor
end

-- The haze between the eye and the opening, which lies over the whole view. It is the viewer's own.
function ViewLighting.veil(distance: number): (Color3, number)
	local camera = workspace.CurrentCamera
	local look = lookAt(if camera then camera.CFrame.Position else Vector3.zero)
	return Lighting.FogColor, haze(look, distance)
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
			local face = if light:IsA("SurfaceLight") or light:IsA("SpotLight") then light.Face else nil
			table.insert(found, {
				distance = distance,
				lamp = {
					position = at.Position,
					facing = if face then at:VectorToWorldSpace(Vector3.FromNormalId(face)) else nil,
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
	local look = lookAt(eye)
	local hazy = haze(look, (position - eye).Magnitude)
	local base = level(look)
	if part.Material == Enum.Material.Neon then
		base = 1 -- shines by itself
	else
		local light = ambient(look)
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
		color = color:Lerp(linear(look.fogColor), hazy)
	end
	return toColor(color / base)
end

return ViewLighting
