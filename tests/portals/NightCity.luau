--!strict
-- A greybox night street for judging how portals look. Not the game's map: that is the world lane's.
-- In a playtest, from the server's command bar, with an optional number of loose rubble pieces to test scale:
--   require(game.ServerScriptService.PortalTests.NightCity)(5000)
-- It stands 1,000 studs south of the plain test map, changes the lighting for the whole place, and moves everyone there.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Bay = require(script.Parent.PortalBay_greybox)

local ORIGIN = Vector3.new(0, 0, 1000)
local STREET = 56 -- width
local LENGTH = 240
local HAZE_END = 380

local WARM = { Color3.fromRGB(205, 122, 50), Color3.fromRGB(215, 150, 76), Color3.fromRGB(190, 96, 40) }
local SIGNS = {
	Color3.fromRGB(60, 225, 255),
	Color3.fromRGB(255, 80, 150),
	Color3.fromRGB(255, 60, 60),
	Color3.fromRGB(120, 255, 200),
	Color3.fromRGB(255, 215, 90),
}
local FACADES = {
	Color3.fromRGB(52, 60, 74),
	Color3.fromRGB(86, 66, 74),
	Color3.fromRGB(70, 58, 50),
	Color3.fromRGB(60, 62, 66),
	Color3.fromRGB(40, 52, 62),
}

return function(rubble: number?)
	local random = Random.new(7)
	local city = Instance.new("Model")
	city.Name = "NightCity_greybox"
	city.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local function block(size: Vector3, at: CFrame, color: Color3, material: Enum.Material?): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.Size = size
		part.CFrame = at
		part.Color = color
		part.Material = material or Enum.Material.Concrete
		part.Parent = city
		return part
	end
	local function light(
		class: "PointLight" | "SurfaceLight",
		parent: BasePart,
		color: Color3,
		range: number,
		brightness: number
	)
		local new = Instance.new(class) :: any
		new.Color, new.Range, new.Brightness = color, range, brightness
		new.Shadows = class == "PointLight" and range > 30
		new.Parent = parent
		return new
	end

	-- One side of a building: `face` stands at the middle of its foot, looking out over the street.
	local function facade(
		face: CFrame,
		width: number,
		height: number,
		color: Color3,
		detailed: boolean,
		clear: number
	)
		local dark = color:Lerp(Color3.new(), 0.45)
		for floor = 1, height // 10 do
			if floor > 1 or clear == 0 then
				block(Vector3.new(width + 1, 0.8, 1.6), face * CFrame.new(0, floor * 10, -0.4), dark)
			end
			local lit = random:NextNumber() -- windows light up in clusters
			for column = 0, width // 6 - 1 do
				local x = -width / 2 + 4 + column * 6
				if floor == 1 and math.abs(x) < clear then
					continue
				end
				local on = random:NextNumber() < (if lit > 0.55 then 0.6 else 0.12)
				local at = face * CFrame.new(x, floor * 10 - 5, -0.1)
				local tint = if random:NextNumber() < 0.07 then SIGNS[1] else WARM[random:NextInteger(1, 3)]
				block(
					Vector3.new(3, 3.6, 0.5),
					at,
					if on then tint else Color3.fromRGB(18, 22, 30),
					if on then Enum.Material.Neon else Enum.Material.Glass
				)
				if detailed then
					block(Vector3.new(0.4, 3.6, 0.7), at, dark)
					block(Vector3.new(3.8, 0.4, 1), at * CFrame.new(0, -2, 0), dark)
				end
			end
		end
		if detailed then
			for _ = 1, 5 do -- cooling units
				local at = face
					* CFrame.new(
						random:NextInteger(-width // 2 + 3, width // 2 - 3),
						random:NextInteger(14, 40),
						-1.2
					)
				block(Vector3.new(3, 2, 2), at, Color3.fromRGB(80, 84, 88), Enum.Material.Metal)
				block(Vector3.new(1.4, 1.4, 0.2), at * CFrame.new(-0.5, 0, -1), Color3.fromRGB(20, 22, 26))
			end
			for side = -1, 1, 2 do -- ducts
				block(
					Vector3.new(1, height, 1),
					face * CFrame.new(side * (width / 2 - 1), height / 2, -0.6),
					dark,
					Enum.Material.Metal
				)
			end
		end
	end

	-- `face` as above. `spot` leaves room for a portal bay at street level.
	local function building(face: CFrame, width: number, height: number, spot: boolean)
		local color = FACADES[random:NextInteger(1, #FACADES)]
		block(Vector3.new(width, height, 40), face * CFrame.new(0, height / 2, 20), color).Name = "Mass"
		block(
			Vector3.new(width - 10, 14, 26),
			face * CFrame.new(0, height + 7, 20),
			color:Lerp(Color3.new(), 0.2)
		)
		facade(face, width, height, color, true, if spot then 11 else 0)
		if spot then
			Bay(face * CFrame.new(0, 0, 0), color).Parent = city
		else
			local shop = SIGNS[random:NextInteger(1, #SIGNS)]
			block(
				Vector3.new(width * 0.6, 1, 0.4),
				face * CFrame.new(0, 11.5, -1.6),
				shop,
				Enum.Material.Neon
			)
			local glass = block(
				Vector3.new(width * 0.5, 7, 0.4),
				face * CFrame.new(0, 4, -0.2),
				WARM[2],
				Enum.Material.Neon
			)
			glass.Color = Color3.fromRGB(105, 64, 34)
			light("SurfaceLight", glass, WARM[1], 24, 1.5).Face = Enum.NormalId.Front
		end
		if random:NextNumber() < 0.7 then -- a blade sign made of pixels
			local sign = SIGNS[random:NextInteger(1, #SIGNS)]
			local at = face * CFrame.new(random:NextNumber(-0.3, 0.3) * width, random:NextInteger(18, 28), -3)
			block(Vector3.new(0.6, 12, 4), at, Color3.fromRGB(20, 22, 28), Enum.Material.Metal)
			for row = 0, 10 do
				for column = 0, 2 do
					if random:NextNumber() < 0.55 then
						block(
							Vector3.new(0.8, 0.8, 0.8),
							at * CFrame.new(0, row - 5, column - 1),
							sign,
							Enum.Material.Neon
						)
					end
				end
			end
			light(
				"PointLight",
				block(Vector3.one, at * CFrame.new(0, 0, -3), sign, Enum.Material.Neon),
				sign,
				26,
				2
			)
		end
	end

	-- Ground: dark and wet, with puddles.
	for x = -4, 4 do
		for z = -9, 9 do
			local shade = random:NextInteger(26, 34)
			local plate = block(
				Vector3.new(16, 2, 16),
				CFrame.new(x * 16, -1, z * 16),
				Color3.fromRGB(shade, shade + 3, shade + 8),
				Enum.Material.SmoothPlastic
			)
			plate.Reflectance = 0.06
		end
	end
	for _ = 1, 26 do
		local puddle = block(
			Vector3.new(random:NextInteger(3, 12), 0.06, random:NextInteger(3, 12)),
			CFrame.new(random:NextInteger(-22, 22), 0.02, random:NextInteger(-110, 110)),
			Color3.fromRGB(16, 20, 28),
			Enum.Material.SmoothPlastic
		)
		puddle.Reflectance = 0.3
	end
	for side = -1, 1, 2 do
		block(
			Vector3.new(6, 0.5, LENGTH),
			CFrame.new(side * (STREET / 2 - 3), 0.25, 0),
			Color3.fromRGB(50, 54, 62)
		)
	end

	-- Both sides of the street, then a building across each end. Every other building has a portal spot.
	for side = -1, 1, 2 do
		for index = 0, 5 do
			local z = -LENGTH / 2 + 20 + index * 40
			local at = CFrame.new(side * STREET / 2, 0, z) * CFrame.Angles(0, side * math.pi / 2, 0)
			building(at, 38, random:NextInteger(6, 13) * 10, (index + side) % 2 == 0)
		end
	end
	for side = -1, 1, 2 do
		building(
			CFrame.new(0, 0, side * LENGTH / 2) * CFrame.Angles(0, if side == 1 then 0 else math.pi, 0),
			STREET,
			70,
			true
		)
	end
	for index = 1, 16 do -- towers in the haze
		local angle = index / 16 * math.pi * 2
		local height = random:NextInteger(16, 34) * 10
		local at = CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, random:NextInteger(210, 330))
		local width = random:NextInteger(30, 60)
		block(Vector3.new(width, height, 40), at * CFrame.new(0, height / 2, 20), FACADES[index % 5 + 1])
		facade(at, width, height, FACADES[index % 5 + 1], false, 0)
	end
	for index = 0, 3 do -- the sky
		local at = CFrame.Angles(0, index * math.pi / 2, 0) * CFrame.new(0, 150, HAZE_END + 20)
		block(Vector3.new(HAZE_END * 2 + 60, 600, 4), at, Color3.new()).CastShadow = false
	end
	block(Vector3.new(HAZE_END * 2 + 60, 4, HAZE_END * 2 + 60), CFrame.new(0, 400, 0), Color3.new()).CastShadow =
		false
	for index = 0, 11 do -- lamps
		local side = if index % 2 == 0 then -1 else 1
		local foot = CFrame.new(side * 20, 0, -110 + index * 20)
		block(
			Vector3.new(0.6, 14, 0.6),
			foot * CFrame.new(0, 7, 0),
			Color3.fromRGB(38, 42, 50),
			Enum.Material.Metal
		)
		local head = block(
			Vector3.new(3, 0.5, 0.8),
			foot * CFrame.new(-side * 1.5, 14, 0),
			WARM[2],
			Enum.Material.Neon
		)
		light("PointLight", head, WARM[2], 34, 2.2)
	end
	for _ = 1, rubble or 0 do
		local pile = CFrame.new(random:NextInteger(-11, 11) * 2, 0, random:NextInteger(-11, 11) * 10)
		block(
			Vector3.one * random:NextInteger(1, 3) * 0.7,
			pile
				* CFrame.new(random:NextNumber(-4, 4), random:NextNumber(0, 2.5), random:NextNumber(-4, 4))
				* CFrame.Angles(0, random:NextNumber(0, 6), 0),
			FACADES[random:NextInteger(1, #FACADES)]
		)
	end

	local clouds = block(Vector3.new(STREET, 1, LENGTH), CFrame.new(0, 60, 0), Color3.new())
	clouds.Transparency, clouds.CanCollide, clouds.CanQuery = 1, false, false
	local rain = Instance.new("ParticleEmitter")
	rain.Rate = 400
	rain.Lifetime = NumberRange.new(0.8)
	rain.Speed = NumberRange.new(85)
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.Size = NumberSequence.new(0.35)
	rain.Squash = NumberSequence.new(3)
	rain.Transparency = NumberSequence.new(0.75)
	rain.Color = ColorSequence.new(Color3.fromRGB(170, 190, 215))
	rain.LightInfluence = 0.4
	rain.Parent = clouds

	city:PivotTo(CFrame.new(ORIGIN) * city:GetPivot())
	city.Parent = workspace

	Lighting.LightingStyle = Enum.LightingStyle.Realistic
	Lighting.PrioritizeLightingQuality = true
	Lighting.ClockTime = 0
	Lighting.Brightness = 0.6
	Lighting.Ambient = Color3.fromRGB(34, 42, 56)
	Lighting.OutdoorAmbient = Color3.fromRGB(38, 48, 66)
	Lighting.EnvironmentDiffuseScale = 0.3
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.GlobalShadows = true
	-- Fog keeps its colour at night, where Atmosphere goes black. Everything past FogEnd takes that colour, so a box out
	-- there stands in for a hazy sky.
	Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = 0, HAZE_END, Color3.fromRGB(38, 60, 78)
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity, bloom.Size, bloom.Threshold = 0.6, 28, 1.1
	bloom.Parent = Lighting

	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.CFrame = CFrame.new(ORIGIN + Vector3.new(0, 5, 0))
		end
	end
end
