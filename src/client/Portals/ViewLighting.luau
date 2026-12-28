--!strict
-- Brings what a see-through view shows close to the real scene. A ViewportFrame has one ambient colour and one sun:
-- no lamps, no fog, no sky, no shadows. So the light of lamps, and the haze, are mixed into the copies' colours.

local Lighting = game:GetService("Lighting")

local PortalView = require(game:GetService("ReplicatedStorage").Shared.Config.PortalView)
local Profile = require(script.Parent.Parent.CityLight.Profile)

-- A light, as it is remembered while a view is built.
export type Lamp = { position: Vector3, facing: Vector3?, edge: number, range: number, light: Vector3 }

local ViewLighting = {}

-- Light adds up in linear terms. Colours are their square root, which is what ViewportFrames measured closest to.
local function linear(color: Color3): Vector3
	return Vector3.new(color.R ^ 2, color.G ^ 2, color.B ^ 2)
end
local function toColor(light: Vector3): Color3
	return Color3.new(math.min(1, light.X ^ 0.5), math.min(1, light.Y ^ 0.5), math.min(1, light.Z ^ 0.5))
end

-- What the screen does to a picture in the end. A view is drawn with the grading of the place it is seen from, so its
-- colours are baked to come out as they will with the exit's own.
type Grade = { exposure: number, brightness: number, contrast: number, saturation: number, tint: Color3 }
local PLAIN: Grade =
	{ exposure = 0, brightness = 0, contrast = 0, saturation = 0, tint = Color3.new(1, 1, 1) }

-- The light of a place: the city's look at that height, or where there is no city, what Lighting holds.
type Look = {
	outdoor: Color3,
	shade: Color3,
	brightness: number,
	sun: Color3,
	fogColor: Color3,
	hazeAt: ((distance: number) -> number)?, -- how much of it lies over something this far away
	grade: Grade,
	sky: { [string]: any }?, -- the city's, see Config/CityLight
}

local function lookAt(position: Vector3): Look
	local city = Profile.at(position)
	local lighting: any = if city then city.lighting else Lighting
	return {
		outdoor = lighting.OutdoorAmbient,
		shade = if city then city.portal.shade else Color3.new(1, 1, 1),
		-- The city's real Brightness would clip a view's one sun, so its looks name their own.
		brightness = if city then city.portal.brightness else Lighting.Brightness,
		sun = if city then city.portal.sun else Color3.new(1, 1, 1),
		fogColor = if city then city.portal.haze else Lighting.FogColor,
		hazeAt = if city
			then function(distance: number): number
				return 1 - math.exp(-distance / city.portal.air)
			end
			elseif Lighting.FogEnd < 10000 then function(distance: number): number
				return math.clamp(
					(distance - Lighting.FogStart) / (Lighting.FogEnd - Lighting.FogStart),
					0,
					1
				)
			end
			else nil,
		grade = if city
			then {
				exposure = city.lighting.ExposureCompensation,
				brightness = city.ColorCorrectionEffect.Brightness,
				contrast = city.ColorCorrectionEffect.Contrast,
				saturation = city.ColorCorrectionEffect.Saturation,
				tint = city.ColorCorrectionEffect.TintColor,
			}
			else PLAIN,
		sky = if city then city.portal else nil,
	}
end

local GREY = Vector3.new(0.299, 0.587, 0.114)
local function regrade(light: Vector3, from: Grade, to: Grade): Vector3
	if from == to then
		return light
	end
	-- On to what the screen would show with `to`
	local shown = toColor(light * 2 ^ to.exposure)
	local v = Vector3.new(shown.R * to.tint.R, shown.G * to.tint.G, shown.B * to.tint.B)
	v = (Vector3.one * v:Dot(GREY)):Lerp(v, 1 + to.saturation)
	v = (v - Vector3.one * 0.5) * (1 + to.contrast) + Vector3.one * (0.5 + to.brightness)
	-- and back to what gives that with `from`.
	v = (v:Max(Vector3.zero) - Vector3.one * (0.5 + from.brightness)) / (1 + from.contrast)
		+ Vector3.one * 0.5
	v = (Vector3.one * v:Dot(GREY)):Lerp(v, 1 / (1 + from.saturation)):Max(Vector3.zero)
	v = Vector3.new(v.X / from.tint.R, v.Y / from.tint.G, v.Z / from.tint.B)
	return v * v * 2 ^ -from.exposure
end

local function ambient(look: Look): Vector3
	local light = linear(look.outdoor) + Vector3.one * PortalView.FillLight * look.brightness
	return light * Vector3.new(look.shade.R, look.shade.G, look.shade.B)
end

-- The view's own ambient light, a plain grey. Colours can only be darkened below it, so it is as bright as the scene's
-- light or haze, whichever is more.
local function level(look: Look): number
	local light = ambient(look)
	local most = math.max(light.X, light.Y, light.Z)
	if look.hazeAt then
		local fog = linear(look.fogColor)
		most = math.max(most, fog.X, fog.Y, fog.Z)
	end
	return math.min(1, most)
end

-- How much of the haze lies over something this far away.
local function haze(look: Look, distance: number): number
	return if look.hazeAt then look.hazeAt(distance) else 0
end

-- How much of the ground in front of an exit the sun reaches. Views have no shadows, and most streets lie in one.
local SUN_SPOTS = { -15, -5, 5, 15 }
local sunny: { [ViewportFrame]: { exit: CFrame, share: number } } = {}
local function sunShare(viewport: ViewportFrame, exit: CFrame, toSun: Vector3): number
	local known = sunny[viewport]
	if known and known.exit == exit then
		return known.share
	end
	local lit = 0
	for _, x in SUN_SPOTS do
		for z = 1, 4 do
			if not workspace:Raycast(exit * Vector3.new(x, 0, z * -8), toSun * 500) then
				lit += 1 / 16
			end
		end
	end
	sunny[viewport] = { exit = exit, share = lit }
	return lit
end

function ViewLighting.apply(viewport: ViewportFrame, exit: CFrame)
	local look = lookAt(exit.Position)
	local sun = Lighting:GetSunDirection()
	local toSun = if sun.Y > 0 then sun else Lighting:GetMoonDirection()
	local share = sunShare(viewport, exit, toSun)
	viewport.LightDirection = -toSun
	local strength = toColor(Vector3.one * PortalView.SunLight * look.brightness * share)
	viewport.LightColor =
		Color3.new(strength.R * look.sun.R, strength.G * look.sun.G, strength.B * look.sun.B)
	viewport.Ambient = toColor(Vector3.one * level(look))
end

-- The sky in one direction.
local SKY_STEPS = { 0, 6, 12, 25, 60 } -- degrees up
local function skyAt(look: Look, direction: Vector3, toSun: Vector3): Color3
	local sky = look.sky
	if not sky then
		return if look.hazeAt then look.fogColor else PortalView.SkyColor
	end
	local up = math.deg(math.asin(math.clamp(direction.Y, -1, 1)))
	local color: Color3 = sky.sky0
	for index = 2, #SKY_STEPS do
		local low, high = SKY_STEPS[index - 1], SKY_STEPS[index]
		color = color:Lerp(sky[`sky{high}`], math.clamp((up - low) / (high - low), 0, 1))
	end
	-- Warmer along the horizon on the sun's side. Its disc is left out: one colour goes right across the window.
	local along = math.max(0, (direction * Vector3.new(1, 0, 1)):Dot((toSun * Vector3.new(1, 0, 1)).Unit)) ^ 3
	return color:Lerp(sky.glow, sky.glowing * 0.5 * along * math.exp(-math.max(0, up) / 8))
end

-- What lies behind everything in a view, from the top of its window to the bottom. `directionAt` tells where the eye
-- looks through the window that far down.
local SKY_POINTS = 10
function ViewLighting.sky(
	exit: CFrame,
	entry: Vector3,
	directionAt: (share: number) -> Vector3
): ColorSequence
	local look, seenBy = lookAt(exit.Position), lookAt(entry).grade
	local toSun = Lighting:GetSunDirection()
	local points: { ColorSequenceKeypoint } = {}
	for index = 0, SKY_POINTS do
		local share = index / SKY_POINTS
		local color = skyAt(look, directionAt(share), toSun)
		points[index + 1] =
			ColorSequenceKeypoint.new(share, toColor(regrade(linear(color), seenBy, look.grade)))
	end
	return ColorSequence.new(points)
end

-- The haze between the eye and the opening, which lies over the whole view. It is the viewer's own.
function ViewLighting.veil(distance: number): (Color3, number)
	local camera = workspace.CurrentCamera
	local look = lookAt(if camera then camera.CFrame.Position else Vector3.zero)
	return look.fogColor, haze(look, distance)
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
					edge = if face then math.cos(math.rad((light :: any).Angle / 2)) else -1,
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

-- Whether a part this large, this far from a lamp, reaches into its cone.
local function isInCone(lamp: Lamp, offset: Vector3, reach: number): boolean
	return lamp.facing == nil or offset:Dot(lamp.facing) + reach * 0.3 > offset.Magnitude * lamp.edge
end

-- Whether nothing stands between a lamp and a part.
local function isReached(lamp: Lamp, part: BasePart, offset: Vector3, reach: number): boolean
	local hit = workspace:Raycast(lamp.position, offset)
	return not hit
		or hit.Instance == part
		or hit.Distance > offset.Magnitude - reach
		or hit.Instance.Transparency > 0
end

-- The colour a copy needs to look like its source does in the scene, seen from `eye`, and what does the same for the
-- colours painted on it. Those can need less light than the part: see SurfaceGui.LightInfluence.
-- ponytail: one colour per part, so a lamp lights a whole wall evenly. Set when copied:
-- lamps that move or flicker need a new bake.
function ViewLighting.bake(
	part: BasePart,
	lamps: { Lamp },
	eye: Vector3,
	entry: Vector3
): (Color3, (color: Color3, lightInfluence: number) -> Color3)
	local position, size = part.Position, part.Size
	local look = lookAt(eye)
	-- Of something large, such as a street, the near part is most of what is seen.
	local reach = size.Magnitude / 2
	local hazy = haze(look, math.max(0, (position - eye).Magnitude - reach * 0.6))
	-- Neon shines by itself.
	local isNeon = part.Material == Enum.Material.Neon
	local base = if isNeon then 1 else level(look)
	local light = if isNeon then Vector3.one else ambient(look)
	if not isNeon then
		local isFlat = size.Y < math.min(size.X, size.Z)
		for _, lamp in lamps do
			local offset = position - lamp.position
			local distance = math.max(0, offset.Magnitude - reach * 0.3)
			if
				distance < lamp.range
				and isInCone(lamp, offset, reach)
				and isReached(lamp, part, offset, reach)
			then
				-- A lamp only lights a patch of something large.
				local share = lamp.range / (lamp.range + reach * 2)
				-- Light from above falls flat on a floor and only grazes a wall.
				local steep = if offset.Magnitude > 0.1 then math.abs(offset.Unit.Y) else 0.7
				local facing = if isFlat then steep else math.sqrt(math.max(0, 1 - steep * steep))
				local strength = (1 - distance / lamp.range) ^ 2 * share * facing
				light += lamp.light * strength
			end
		end
	end
	local seenBy = lookAt(entry).grade
	local function shade(color: Color3, lightInfluence: number): Color3
		local shown = linear(color) * (Vector3.one + (light - Vector3.one) * lightInfluence)
		if hazy > 0 then
			shown = shown:Lerp(linear(look.fogColor), hazy)
		end
		return toColor(regrade(shown, seenBy, look.grade) / base)
	end
	return shade(part.Color, 1), shade
end

-- The pool of light on the ground in front of an exit, from its gate and its own ring. It fills the lower half of the
-- picture up close, and a copy of the street has one colour, so the pool is made of thin discs, one inside the other.
local POOL_NEAR = 9 -- lamps this close to the exit light its pool
local POOL_RINGS = 12
local POOL_ALPHA = 0.4
function ViewLighting.pool(lamps: { Lamp }, exit: CFrame, entry: Vector3, params: RaycastParams): { BasePart }
	local parts: { BasePart } = {}
	local from = exit.Position + exit.LookVector
	local ground = workspace:Raycast(from, Vector3.yAxis * -12, params)
	if not ground or ground.Normal.Y < 0.95 or not ground.Instance:IsA("BasePart") then
		return parts
	end
	local near: { Lamp } = {}
	local radius = 0
	for _, lamp in lamps do
		if (lamp.position - exit.Position).Magnitude < POOL_NEAR then
			table.insert(near, lamp)
			radius = math.max(radius, lamp.range)
		end
	end
	local look, seenBy = lookAt(exit.Position), lookAt(entry).grade
	local color, base = linear(ground.Instance.Color), level(look)
	local function colorAt(distance: number): Vector3
		local light = ambient(look)
		local spot = ground.Position + exit.LookVector * distance
		for _, lamp in near do
			local offset = spot - lamp.position
			local length = offset.Magnitude
			if length < lamp.range and isInCone(lamp, offset, 0) then
				light += lamp.light * (1 - (length / lamp.range) ^ 2) ^ 2 * math.abs(offset.Y / length)
			end
		end
		local shown = toColor(regrade(color * light, seenBy, look.grade) / base)
		return Vector3.new(shown.R, shown.G, shown.B)
	end
	local under = colorAt(math.huge) -- what the ring outside this one shows
	for ring = POOL_RINGS, 1, -1 do
		local over = colorAt(radius * (ring - 0.5) / POOL_RINGS)
		local mix = (over - under * (1 - POOL_ALPHA)) / POOL_ALPHA
		under = over
		local disc = Instance.new("Part")
		disc.Shape = Enum.PartType.Cylinder
		disc.Anchored = true
		disc.Material = Enum.Material.SmoothPlastic
		disc.Color = Color3.new(math.clamp(mix.X, 0, 1), math.clamp(mix.Y, 0, 1), math.clamp(mix.Z, 0, 1))
		disc.Transparency = 1 - POOL_ALPHA
		disc.Size = Vector3.new(0.01, 2 * radius * ring / POOL_RINGS, 2 * radius * ring / POOL_RINGS)
		disc.CFrame = CFrame.new(ground.Position + Vector3.yAxis * (0.004 * (POOL_RINGS - ring)))
			* CFrame.Angles(0, 0, math.pi / 2)
		table.insert(parts, disc)
	end
	return parts
end

return ViewLighting
