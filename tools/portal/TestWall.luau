--!strict
-- In Studio's command bar: require(game.ReplicatedStorage.PortalTest.TestWall).buildWithStills()
-- A small wall to judge portal sheets on: near-black voxel city, one warm lamp, wet ground, two spots.
-- Test scenery only. The spots (stepped reveal, light line, letter) are the part meant for reuse on the map.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.PortalSurface)

local TestWall = {}

local WALL_HEIGHT = 26
local WALL_HALF = 38
local TILE = 4
local SHEET_BOTTOM = 2.4
-- The reveal: thin steps from the wall's face in to the sheet.
local STEPS = 3
local STEP_WIDTH = 0.34
local STEP_DEPTH = 0.42

local STONE = Color3.fromRGB(47, 51, 64)
local DARK = Color3.fromRGB(26, 28, 37)
local TRIM = Color3.fromRGB(78, 80, 96)

local LETTERS: { [string]: { string } } = {
	A = {
		"..####..",
		".######.",
		"##....##",
		"##....##",
		"##....##",
		"########",
		"########",
		"##....##",
		"##....##",
		"##....##",
	},
	B = {
		"######..",
		"#######.",
		"##...##.",
		"##...##.",
		"######..",
		"#######.",
		"##....##",
		"##....##",
		"#######.",
		"######..",
	},
}

local function box(
	parent: Instance,
	name: string,
	center: Vector3,
	size: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = CFrame.new(center)
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Four bars around an opening. inner is the opening's size.
local function ring(
	parent: Instance,
	name: string,
	center: Vector3,
	inner: Vector2,
	bar: number,
	depth: number,
	color: Color3,
	material: Enum.Material?
)
	local x, y = inner.X / 2 + bar / 2, inner.Y / 2 + bar / 2
	local across, up = Vector3.new(inner.X + bar * 2, bar, depth), Vector3.new(bar, inner.Y, depth)
	box(parent, name, center + Vector3.new(0, y, 0), across, color, material)
	box(parent, name, center - Vector3.new(0, y, 0), across, color, material)
	box(parent, name, center + Vector3.new(x, 0, 0), up, color, material)
	box(parent, name, center - Vector3.new(x, 0, 0), up, color, material)
end

local function letter(parent: Instance, name: string, corner: Vector3)
	local cell = 0.36
	for row, line in LETTERS[name] do
		-- One part per run of cells keeps the count low.
		local first, last = line:find("#+")
		while first and last do
			local length = last - first + 1
			local center = corner + Vector3.new((first - 1 + length / 2) * cell, -(row - 0.5) * cell, 0.12)
			local size = Vector3.new(length * cell, cell, 0.24)
			box(parent, "Letter", center, size, Color3.fromRGB(206, 208, 216))
			first, last = line:find("#+", last + 1)
		end
	end
end

local function spot(parent: Instance, x: number, name: string): BasePart
	local model = Instance.new("Model")
	model.Name = `Spot{name}`
	local size = Config.SIZE
	local sheetZ = -STEPS * STEP_DEPTH - 0.2
	local center = Vector3.new(x, SHEET_BOTTOM + size.Y / 2, 0)

	for step = 1, STEPS do
		local inner = size + Vector2.one * 2 * STEP_WIDTH * (step - 1)
		local z = -(STEPS - step + 0.5) * STEP_DEPTH
		local tone = DARK:Lerp(TRIM, step / STEPS)
		-- Each bar reaches back behind the one before it, so there are no gaps.
		ring(
			model,
			"Step",
			center + Vector3.new(0, 0, z - 0.6),
			inner,
			STEP_WIDTH,
			STEP_DEPTH + 1.2,
			tone,
			Enum.Material.Concrete
		)
	end
	-- Inset light line, tucked in the corner of the outer step.
	local lineInner = size + Vector2.one * 2 * (STEP_WIDTH * 2 - 0.05)
	ring(
		model,
		"LightLine",
		center + Vector3.new(0, 0, -STEP_DEPTH + 0.03),
		lineInner,
		0.05,
		0.05,
		Color3.fromRGB(92, 34, 210),
		Enum.Material.Neon
	)
	-- Bolts on the outer trim.
	local outer = size / 2 + Vector2.one * STEP_WIDTH * 2.5
	for _, sx in { -1, 1 } do
		for _, sy in { -1, -0.33, 0.33, 1 } do
			box(
				model,
				"Bolt",
				center + Vector3.new(sx * outer.X, sy * outer.Y, 0.03),
				Vector3.new(0.14, 0.14, 0.1),
				Color3.fromRGB(110, 112, 124),
				Enum.Material.Metal
			)
		end
	end
	-- The dark back of the bay, and two shallow treads up to it.
	box(
		model,
		"BayBack",
		center + Vector3.new(0, 0, sheetZ - 2.2),
		Vector3.new(size.X + 1, size.Y + 1, 0.4),
		Color3.fromRGB(8, 6, 16)
	)
	for _, side in { -1, 1 } do
		box(
			model,
			"BaySide",
			center + Vector3.new(side * (size.X / 2 + 0.2), 0, sheetZ - 1),
			Vector3.new(0.4, size.Y + 0.8, 2.4),
			DARK
		)
		box(
			model,
			"BaySide",
			center + Vector3.new(0, side * (size.Y / 2 + 0.2), sheetZ - 1),
			Vector3.new(size.X + 0.8, 0.4, 2.4),
			DARK
		)
	end
	box(
		model,
		"Tread",
		Vector3.new(x, 0.3, 1.5),
		Vector3.new(16, 0.6, 3),
		STONE:Lerp(DARK, 0.5),
		Enum.Material.Concrete
	)
	box(
		model,
		"Tread",
		Vector3.new(x, 0.85, 0.6),
		Vector3.new(15, 0.5, 1.2),
		STONE:Lerp(DARK, 0.3),
		Enum.Material.Concrete
	)

	letter(model, name, Vector3.new(x - size.X / 2 - 1, SHEET_BOTTOM + size.Y + 5.1, 0))

	local anchor = box(
		model,
		"Anchor",
		center + Vector3.new(0, 0, sheetZ),
		Vector3.new(size.X, size.Y, 0.2),
		Color3.new()
	)
	-- Front faces out of the wall.
	anchor.CFrame = CFrame.new(anchor.Position) * CFrame.Angles(0, math.pi, 0)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	CollectionService:AddTag(anchor, Config.TAG)
	model.Parent = parent
	return anchor
end

local function night()
	Lighting:ClearAllChildren()
	Lighting.ClockTime = 0
	Lighting.Brightness = 1
	Lighting.Ambient = Color3.fromRGB(34, 40, 58)
	Lighting.OutdoorAmbient = Color3.fromRGB(38, 46, 68)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.8
	Lighting.LightingStyle = Enum.LightingStyle.Realistic
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity, bloom.Size, bloom.Threshold = 0.4, 24, 1.1
	bloom.Parent = Lighting
	local haze = Instance.new("Atmosphere")
	haze.Density = 0.28
	haze.Color = Color3.fromRGB(52, 74, 104)
	haze.Decay = Color3.fromRGB(22, 30, 48)
	haze.Parent = Lighting
end

function TestWall.build(): { BasePart }
	night()
	local folder = Instance.new("Folder")
	folder.Name = "PortalTestWall"
	local random = Random.new(7)
	local spots = { { x = 0, name = "A" }, { x = 24, name = "B" } }

	-- Wall tiles, leaving a clean opening at each spot.
	local halfOpen = Config.SIZE / 2 + Vector2.one * STEP_WIDTH * STEPS
	local low, high =
		SHEET_BOTTOM + Config.SIZE.Y / 2 - halfOpen.Y, SHEET_BOTTOM + Config.SIZE.Y / 2 + halfOpen.Y
	local function tiles(x0: number, x1: number, y0: number, y1: number)
		local columns, rows =
			math.max(1, math.round((x1 - x0) / TILE)), math.max(1, math.round((y1 - y0) / TILE))
		local size = Vector2.new((x1 - x0) / columns, (y1 - y0) / rows)
		for column = 0, columns - 1 do
			for row = 0, rows - 1 do
				local at = Vector3.new(x0 + (column + 0.5) * size.X, y0 + (row + 0.5) * size.Y, -1)
				local tone = STONE:Lerp(DARK, random:NextNumber(0, 0.45))
				box(
					folder,
					"Tile",
					at,
					Vector3.new(size.X - 0.08, size.Y - 0.08, 2),
					tone,
					Enum.Material.Concrete
				)
			end
		end
	end
	local from = -WALL_HALF
	for _, place in spots do
		tiles(from, place.x - halfOpen.X, 0, WALL_HEIGHT)
		tiles(place.x - halfOpen.X, place.x + halfOpen.X, 0, low)
		tiles(place.x - halfOpen.X, place.x + halfOpen.X, high, WALL_HEIGHT)
		from = place.x + halfOpen.X
	end
	tiles(from, WALL_HALF, 0, WALL_HEIGHT)
	box(
		folder,
		"Backing",
		Vector3.new(0, WALL_HEIGHT / 2, -4.6),
		Vector3.new(WALL_HALF * 2, WALL_HEIGHT, 1),
		Color3.fromRGB(12, 13, 18)
	)

	-- Voxel depth: ledges, ducts and a cluster of small lit windows, away from the spots.
	box(
		folder,
		"Ledge",
		Vector3.new(0, 20.6, 0.5),
		Vector3.new(WALL_HALF * 2, 0.6, 1),
		DARK,
		Enum.Material.Metal
	)
	box(
		folder,
		"Ledge",
		Vector3.new(0, 21.1, 0.3),
		Vector3.new(WALL_HALF * 2, 0.4, 0.6),
		TRIM,
		Enum.Material.Metal
	)
	for _, x in { -13.5, -12.7, 35.5 } do
		box(folder, "Duct", Vector3.new(x, 10.3, 0.3), Vector3.new(0.5, 20.6, 0.6), DARK, Enum.Material.Metal)
	end
	for column = 0, 5 do
		for row = 0, 3 do
			local at = Vector3.new(-32 + column * 2.6, 6 + row * 3.4, 0.02)
			box(folder, "WindowFrame", at, Vector3.new(1.5, 2, 0.3), DARK)
			if random:NextNumber() < 0.38 then
				box(
					folder,
					"Window",
					at + Vector3.new(0, 0, 0.06),
					Vector3.new(1.1, 1.6, 0.3),
					Color3.fromRGB(255, 118, 36),
					Enum.Material.Neon
				)
			end
		end
	end

	-- Wet ground: dark slabs, some smooth enough to mirror the lights.
	for x = -WALL_HALF, WALL_HALF - 1, TILE do
		for z = 0, 76, TILE do
			local wet = random:NextNumber() < 0.45
			local tone = Color3.fromRGB(30, 32, 41):Lerp(Color3.fromRGB(16, 18, 25), random:NextNumber())
			local slab = box(
				folder,
				"Slab",
				Vector3.new(x + TILE / 2, -0.5 - random:NextNumber(0, 0.05), z + TILE / 2),
				Vector3.new(TILE - 0.05, 1, TILE - 0.05),
				tone,
				if wet then Enum.Material.SmoothPlastic else Enum.Material.Slate
			)
			slab.Reflectance = if wet then 0.08 else 0
		end
	end
	box(folder, "Ground", Vector3.new(0, -1.1, 40), Vector3.new(400, 1, 400), Color3.fromRGB(12, 13, 18))

	-- One warm lamp.
	local lampAt = Vector3.new(-12, 0, 9)
	box(
		folder,
		"LampPost",
		lampAt + Vector3.new(0, 4.5, 0),
		Vector3.new(0.4, 9, 0.4),
		DARK,
		Enum.Material.Metal
	)
	box(
		folder,
		"LampFoot",
		lampAt + Vector3.new(0, 0.3, 0),
		Vector3.new(1.2, 0.6, 1.2),
		DARK,
		Enum.Material.Metal
	)
	local head = box(
		folder,
		"LampHead",
		lampAt + Vector3.new(0, 9.4, 0),
		Vector3.new(1, 0.8, 1),
		Color3.fromRGB(255, 190, 110),
		Enum.Material.Neon
	)
	head.CastShadow = false
	local cap = box(
		folder,
		"LampCap",
		lampAt + Vector3.new(0, 10, 0),
		Vector3.new(1.4, 0.4, 1.4),
		DARK,
		Enum.Material.Metal
	)
	cap.CastShadow = false
	local lamp = Instance.new("PointLight")
	lamp.Color = Color3.fromRGB(255, 176, 96)
	lamp.Range = 30
	lamp.Brightness = 2
	lamp.Shadows = true
	lamp.Parent = head

	local anchors = {}
	for _, place in spots do
		table.insert(anchors, spot(folder, place.x, place.name))
	end
	local spawnPoint = Instance.new("SpawnLocation")
	spawnPoint.Anchored = true
	spawnPoint.Transparency = 1
	spawnPoint.CanCollide = false
	spawnPoint.Size = Vector3.new(6, 1, 6)
	spawnPoint.CFrame = CFrame.new(0, 0.5, 22)
	spawnPoint.Parent = folder
	folder.Parent = workspace
	return anchors
end

-- Builds the wall and leaves each sheet as a still, so the saved place looks right without running anything.
function TestWall.buildWithStills()
	local PortalSurface = require(ReplicatedStorage.Client.Effects.PortalSurface)
	local anchors = TestWall.build()
	assert(PortalSurface.start(true), "the sheets did not start")
	for _, anchor in anchors do
		local eye = anchor.Position + Vector3.new(0, 0, 30)
		for _ = 1, 60 do
			PortalSurface.step(0.05, eye)
		end
		PortalSurface.bakeStill(anchor)
	end
	PortalSurface.stop()
end

return TestWall
