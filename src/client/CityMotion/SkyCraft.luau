--!strict
-- The voxel models of what flies in the sky and glides in the rifts, built on the client from a few parts each.
-- Our own shapes. Forward is -Z. Nothing here can be touched, hit or aimed at.

export type Craft = {
	model: Model,
	parts: { BasePart },
	offsets: { CFrame },
	blinks: { BasePart }, -- lamps that may blink
	trails: { Trail },
}

local PAINT = {
	Color3.fromRGB(202, 196, 182),
	Color3.fromRGB(188, 140, 68),
	Color3.fromRGB(68, 126, 128),
	Color3.fromRGB(146, 78, 66),
	Color3.fromRGB(98, 110, 134),
}
local DARK = Color3.fromRGB(40, 45, 58)
local GLASS = Color3.fromRGB(36, 58, 76)
local HEAD = Color3.fromRGB(255, 234, 190)
local TAIL = Color3.fromRGB(255, 62, 48)
local CYAN = Color3.fromRGB(96, 218, 232)
local AMBER = Color3.fromRGB(255, 178, 82)

local SkyCraft = {}

type Add = (size: Vector3, at: Vector3, colour: Color3, neon: boolean?) -> Part

local function begin(name: string, scale: number): (Craft, Add)
	local model = Instance.new("Model")
	model.Name = name
	local craft: Craft = { model = model, parts = {}, offsets = {}, blinks = {}, trails = {} }
	local function add(size: Vector3, at: Vector3, colour: Color3, neon: boolean?): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored, part.Locked = true, true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = colour
		part.Size = size * scale
		part.CFrame = CFrame.new(at * scale)
		part.Parent = model
		table.insert(craft.parts, part)
		table.insert(craft.offsets, part.CFrame)
		return part
	end
	return craft, add
end

-- A short red streak behind a tail light.
local function streak(craft: Craft, lamp: Part, seconds: number)
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0, lamp.Size.Y * 0.4, 0)
	bottom.Position = -top.Position
	top.Parent, bottom.Parent = lamp, lamp
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.Lifetime = seconds
	trail.Color = ColorSequence.new(TAIL)
	trail.Transparency = NumberSequence.new(0.25, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.FaceCamera = true
	trail.Parent = lamp
	table.insert(craft.trails, trail)
end

local function tails(craft: Craft, add: Add, x: number, y: number, z: number, seconds: number)
	for _, side in { -1, 1 } do
		streak(craft, add(Vector3.new(1.5, 0.9, 0.35), Vector3.new(side * x, y, z), TAIL, true), seconds)
	end
end

-- A small fast passenger craft.
local function skiff(number: number, scale: number, seconds: number): Craft
	local craft, add = begin("skiff", scale)
	local paint = PAINT[number % #PAINT + 1]
	local glow = if number % 2 == 0 then CYAN else AMBER
	add(Vector3.new(5, 2, 10), Vector3.zero, paint)
	add(Vector3.new(3.4, 1.4, 2.6), Vector3.new(0, -0.3, -6.3), paint)
	add(Vector3.new(3.8, 1.4, 3.8), Vector3.new(0, 1.7, -1.4), GLASS)
	add(Vector3.new(0.7, 2.2, 2.4), Vector3.new(0, 2, 3.6), DARK)
	for _, side in { -1, 1 } do
		add(Vector3.new(1.4, 0.6, 2.4), Vector3.new(side * 3.2, -0.2, 2.4), DARK)
		add(Vector3.new(1.7, 1.7, 5), Vector3.new(side * 4.5, -0.2, 2.4), paint)
		add(Vector3.new(1.2, 1.2, 0.4), Vector3.new(side * 4.5, -0.2, 5.1), glow, true)
	end
	add(Vector3.new(2.6, 0.5, 0.3), Vector3.new(0, -0.2, -7.7), HEAD, true)
	add(Vector3.new(0.8, 0.3, 6.4), Vector3.new(0, -1.15, 0), glow, true)
	tails(craft, add, 1.6, 0.2, 5.15, seconds)
	return craft
end

-- A long freight craft with its boxes slung on a keel.
local function hauler(number: number, scale: number, seconds: number): Craft
	local craft, add = begin("hauler", scale)
	local paint = PAINT[number % #PAINT + 1]
	add(Vector3.new(5.4, 4.2, 4.4), Vector3.new(0, 0, -8), paint)
	add(Vector3.new(4.6, 1.5, 0.3), Vector3.new(0, 0.8, -10.3), GLASS)
	add(Vector3.new(3, 1.2, 16), Vector3.new(0, -2.2, 0.6), DARK)
	for i, z in { -3.3, 1.3, 5.9 } do
		add(Vector3.new(5.8, 3.4, 4.2), Vector3.new(0, 0.1, z), PAINT[(number + i * 2) % #PAINT + 1])
	end
	for _, side in { -1, 1 } do
		for _, z in { -6.5, 7 } do
			add(Vector3.new(1.8, 1.8, 3.6), Vector3.new(side * 4.1, -2.2, z), DARK)
			add(Vector3.new(1.3, 0.35, 2.4), Vector3.new(side * 4.1, -3.2, z), CYAN, true)
		end
		add(Vector3.new(1.1, 0.6, 0.3), Vector3.new(side * 1.8, -1, -10.35), HEAD, true)
	end
	add(Vector3.new(5.4, 2.6, 0.6), Vector3.new(0, -0.3, 8.5), DARK)
	tails(craft, add, 1.9, -0.1, 8.9, seconds)
	table.insert(craft.blinks, add(Vector3.new(0.9, 0.6, 0.9), Vector3.new(0, 2.4, -8), AMBER, true))
	return craft
end

function SkyCraft.flier(number: number, scale: number, seconds: number): Craft
	return if number % 3 == 0 then hauler(number, scale, seconds) else skiff(number, scale, seconds)
end

-- Far out, about a hundred studs long.
function SkyCraft.airship(scale: number): Craft
	local craft, add = begin("airship", scale)
	local hull = Color3.fromRGB(104, 112, 132)
	local band = Color3.fromRGB(70, 78, 100)
	add(Vector3.new(24, 22, 52), Vector3.zero, hull)
	for _, way in { -1, 1 } do
		add(Vector3.new(20, 18, 14), Vector3.new(0, 0, way * 33), hull)
		add(Vector3.new(14, 12, 10), Vector3.new(0, 0, way * 45), hull)
		add(Vector3.new(7, 6, 6), Vector3.new(0, 0, way * 53), band)
		add(Vector3.new(24.6, 22.6, 2), Vector3.new(0, 0, way * 17), band)
		add(Vector3.new(24.8, 1.4, 18), Vector3.new(0, -3, way * 8), AMBER, true)
		add(Vector3.new(16, 1.4, 12), Vector3.new(way * 15, 0, 43), band)
		add(Vector3.new(1.4, 16, 12), Vector3.new(0, way * 13, 43), band)
	end
	add(Vector3.new(9, 6, 22), Vector3.new(0, -14, -4), DARK)
	add(Vector3.new(9.4, 1.4, 18), Vector3.new(0, -13.5, -4), HEAD, true)
	table.insert(craft.blinks, add(Vector3.new(2, 2, 2), Vector3.new(0, 0, -57), TAIL, true))
	table.insert(craft.blinks, add(Vector3.new(2, 2, 2), Vector3.new(0, 21.8, 47), TAIL, true))
	return craft
end

-- A little barge with a lamp on its back, seen from above in the dark of a rift.
function SkyCraft.glider(number: number): Craft
	local craft, add = begin("glider", 1)
	local lamp = ({ AMBER, CYAN, HEAD })[number % 3 + 1]
	add(Vector3.new(2.6, 1, 4.6), Vector3.zero, DARK)
	add(Vector3.new(1.5, 0.35, 2.8), Vector3.new(0, 0.65, 0), lamp, true)
	add(Vector3.new(1, 0.35, 0.35), Vector3.new(0, 0.2, 2.4), TAIL, true)
	return craft
end

return SkyCraft
