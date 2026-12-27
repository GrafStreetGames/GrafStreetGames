--!strict

-- Wall-run practice lane beside the firing range. Greybox: shapes and distances only.
local Lane = {}
local steel = Color3.fromRGB(34, 45, 58)
local slate = Color3.fromRGB(76, 93, 108)
local amber = Color3.fromRGB(255, 163, 53)
local mint = Color3.fromRGB(90, 242, 205)

local function block(parent: Instance, name: string, position: Vector3, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Position = position
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Concrete
	part.Parent = parent
	return part
end

-- A wall from the floor up, with a mint strip at run height on both faces.
local function wall(
	parent: Instance,
	name: string,
	x: number,
	z: number,
	width: number,
	depth: number,
	height: number?
)
	local tall = height or 16
	block(parent, name, Vector3.new(x, tall / 2, z), Vector3.new(width, tall, depth), steel)
	local strip =
		block(parent, "Strip", Vector3.new(x, 7, z), Vector3.new(width + 0.1, 0.4, depth + 0.1), mint)
	strip.Material = Enum.Material.Neon
	strip.CanCollide = false
	strip.CanQuery = false
	strip.CanTouch = false
end

function Lane.build(parent: Instance)
	local lane = Instance.new("Folder")
	lane.Name = "WallRunLane_greybox"
	block(lane, "Deck", Vector3.new(111, -1, -67), Vector3.new(130, 2, 166), slate)

	-- One long wall.
	wall(lane, "Long", 60, -62, 2, 100)

	-- Two facing walls, 14 studs apart, overlapping halves.
	wall(lane, "FacingLeft", 82, -30, 2, 32)
	wall(lane, "FacingRight", 98, -56, 2, 32)
	wall(lane, "FacingLeft2", 82, -82, 2, 32)
	wall(lane, "FacingRight2", 98, -108, 2, 32)

	-- An inner corner: run north up the left wall, then east along the end wall.
	wall(lane, "CornerSide", 112, -34, 2, 44)
	wall(lane, "CornerEnd", 127, -57, 32, 2)

	-- A gap with a landing. The floor under it is safe, just slow to climb back from.
	block(lane, "GapStart", Vector3.new(164, 3, -16), Vector3.new(16, 6, 24), slate)
	block(lane, "Landing", Vector3.new(164, 3, -84), Vector3.new(16, 6, 24), slate)
	block(lane, "GapMark", Vector3.new(164, 0.05, -50), Vector3.new(16, 0.1, 44), amber)
	-- Taller than the others: the run starts from a 6 stud platform and lifts from there.
	wall(lane, "GapWall", 155, -58, 2, 56, 24)
	for _, step in { 1, 2 } do
		block(
			lane,
			"GapStep",
			Vector3.new(164, step, -2 + (2 - step) * 4),
			Vector3.new(16, step * 2, 4),
			slate
		)
	end

	lane.Parent = parent
end

return Lane
