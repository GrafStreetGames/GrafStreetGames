--!strict
-- Placeholder gadget shapes, built from blocks in code. Sounds and motion are on
-- the client, with built-in engine sounds, so these stay marked as greybox.
local Models = {}

local frame = Color3.fromRGB(96, 110, 128)
-- Light enough that the shaded side still reads as a wall, not a hole.
local plate = Color3.fromRGB(150, 164, 180)
local rib = Color3.fromRGB(196, 207, 218)
local panel = Color3.fromRGB(118, 134, 154)
local shell = Color3.fromRGB(66, 74, 90)
local mint = Color3.fromRGB(84, 196, 170)
local orange = Color3.fromRGB(255, 163, 53)

-- Blocks are placed around the model's pivot, which is the middle of the shape.
local function block(
	model: Model,
	at: CFrame,
	x: number,
	y: number,
	z: number,
	size: Vector3,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CFrame = at * CFrame.new(x, y, z)
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = model
	return part
end

local function named(name: string, at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = name
	model.WorldPivot = at
	return model
end

-- 8 wide, 4 tall, 1 deep: a framed plate on two feet with one thin accent. It is
-- solid right through, so nothing shoots between its pieces.
function Models.barrier(at: CFrame): Model
	local model = named("Barrier", at)
	for _, side in { -1, 1 } do
		block(model, at, side * 3.75, 0, 0, Vector3.new(0.5, 4, 1), plate)
		block(model, at, side * 3, -1.75, 0, Vector3.new(0.75, 0.5, 2.5), frame)
	end
	block(model, at, 0, -0.25, 0, Vector3.new(7, 3.5, 0.6), panel)
	block(model, at, 0, 1.75, 0, Vector3.new(7, 0.5, 0.9), plate)
	block(model, at, 0, -0.5, 0, Vector3.new(0.5, 3, 0.8), plate)
	local accent = block(model, at, 0, 1.25, 0, Vector3.new(7, 0.25, 0.75), mint)
	accent.Material = Enum.Material.Neon
	-- Voxel trim on both faces. It never stops a shot or a body: the plate does.
	local trim = {}
	for _, side in { -1, 1 } do
		-- Two louvres, a kick plate and a corner block on each half.
		table.insert(trim, block(model, at, side * 1.9, 0.35, 0, Vector3.new(2.25, 0.25, 0.8), rib))
		table.insert(trim, block(model, at, side * 1.9, -0.25, 0, Vector3.new(2.25, 0.25, 0.8), rib))
		table.insert(trim, block(model, at, side * 1.9, -1.6, 0, Vector3.new(3, 0.5, 0.75), frame))
		table.insert(trim, block(model, at, side * 3.1, 0.75, 0, Vector3.new(0.5, 0.5, 0.8), frame))
	end
	for _, part in trim do
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
	end
	return model
end

-- A small canister: eight-sided body, a band, two caps and a lamp that blinks.
function Models.burst(): Model
	local at = CFrame.identity
	local model = named("Burst", at)
	local pieces = {
		block(model, at, 0, 0, 0, Vector3.new(0.7, 0.8, 0.45), shell),
		block(model, at, 0, 0, 0, Vector3.new(0.45, 0.8, 0.7), shell),
		block(model, at, 0, 0.1, 0, Vector3.new(0.76, 0.14, 0.5), orange),
		block(model, at, 0, 0.1, 0, Vector3.new(0.5, 0.14, 0.76), orange),
		block(model, at, 0, 0.47, 0, Vector3.new(0.4, 0.14, 0.4), frame),
		block(model, at, 0, -0.47, 0, Vector3.new(0.4, 0.14, 0.4), frame),
		block(model, at, 0.25, 0.5, 0, Vector3.new(0.3, 0.08, 0.14), frame),
	}
	local lamp = block(model, at, 0, 0.64, 0, Vector3.new(0.22, 0.2, 0.22), orange)
	lamp.Name = "Lamp"
	lamp.Material = Enum.Material.Neon
	table.insert(pieces, lamp)
	-- It bounces by raycast, so its parts never stop shots or bodies.
	for _, part in pieces do
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
	end
	return model
end

function Models.blast(point: Vector3, radius: number): Part
	local marker = Instance.new("Part")
	marker.Name = "Blast"
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.Transparency = 1
	marker.Size = Vector3.one
	marker.Position = point
	marker:SetAttribute("Radius", radius)
	return marker
end

-- The shape shown in the menu.
function Models.build(name: string): Model?
	if name == "Barrier" then
		return Models.barrier(CFrame.identity)
	elseif name == "Burst" then
		return Models.burst()
	end
	return nil
end

return Models
