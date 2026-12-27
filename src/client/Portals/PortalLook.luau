--!strict
-- The parts that make up a portal's frame and its opaque surface. Greybox art: plain parts until there is a style guide.
-- They sit in Workspace, so SceneCopy also shows them inside other portals' views.

local PortalView = require(game:GetService("ReplicatedStorage").Shared.Config.PortalView)

export type Slot = "A" | "B"
export type PortalLook = {
	model: Model,
	-- Lays the parts out around an opening of this size. Called again on every frame of the open and close animation.
	resize: (cframe: CFrame, size: Vector2) -> (),
	-- Hides the surface while the see-through view is shown. Only in the world, never in the copies inside views.
	setSurfaceHidden: (hidden: boolean) -> (),
	setLinked: (linked: boolean) -> (),
}

local PortalLook = {}

local SURFACE_DEPTH = 0.04
local GLOW_WIDTH = 0.12
local SLATS = 5
local MINIMUM = 0.01

-- Both ends have a crest above the opening, so they can be told apart without colour: A one block, B two.
-- Each entry is a block's centre, as a fraction of half the width.
local CRESTS: { [Slot]: { number } } = { A = { 0 }, B = { -0.6, 0.6 } }
local CREST_SIZE = Vector2.new(1.4, 0.7)

function PortalLook.new(slot: Slot, parent: Instance): PortalLook
	local model = Instance.new("Model")
	model.Name = `Portal{slot}_greybox`
	local color = if slot == "A" then PortalView.EndColor.A else PortalView.EndColor.B

	local function part(name: string, material: Enum.Material, partColor: Color3): Part
		local new = Instance.new("Part")
		new.Name = name
		new.Anchored = true
		new.CanCollide = false
		new.CanQuery = false
		new.CanTouch = false
		new.CastShadow = false
		new.Material = material
		new.Color = partColor
		new.Parent = model
		return new
	end

	local sides, glows, crest, slats = {}, {}, {}, {}
	for index = 1, 4 do -- left, right, top, bottom
		sides[index] = part("Side", Enum.Material.SmoothPlastic, PortalView.FrameColor)
		glows[index] = part("Glow", Enum.Material.Neon, color)
	end
	for index in CRESTS[slot] do
		crest[index] = part("Crest", Enum.Material.Neon, color)
	end
	local surface = part("Surface", Enum.Material.SmoothPlastic, color:Lerp(PortalView.FrameColor, 0.7))
	for index = 1, SLATS do
		slats[index] = part("Slat", Enum.Material.Neon, color)
	end
	model.Parent = parent

	local function resize(cframe: CFrame, size: Vector2)
		-- Places a box flat on the wall, `depth` studs thick, with its back on the wall.
		local function place(block: Part, x: number, y: number, width: number, height: number, depth: number)
			block.Size = Vector3.new(math.max(width, MINIMUM), math.max(height, MINIMUM), depth)
			block.CFrame = cframe * CFrame.new(x, y, -depth / 2)
		end
		local x, y = size.X / 2, size.Y / 2
		local frame, depth = PortalView.FrameWidth, PortalView.FrameDepth
		local inner = GLOW_WIDTH / 2 -- the dark bars start behind the glow, so their faces don't flicker
		for index, side in { -1, 1 } do
			place(sides[index], side * (x + (inner + frame) / 2), 0, frame - inner, size.Y + frame * 2, depth)
			place(
				glows[index],
				side * (x + GLOW_WIDTH / 2),
				0,
				GLOW_WIDTH,
				size.Y + GLOW_WIDTH * 2,
				depth * 1.2
			)
			place(sides[index + 2], 0, side * (y + (inner + frame) / 2), size.X, frame - inner, depth)
			place(glows[index + 2], 0, side * (y + GLOW_WIDTH / 2), size.X, GLOW_WIDTH, depth * 1.2)
		end
		for index, at in CRESTS[slot] do
			local height = y + frame + CREST_SIZE.Y / 2
			place(crest[index], at * x, height, CREST_SIZE.X, CREST_SIZE.Y, depth)
		end
		place(surface, 0, 0, size.X, size.Y, SURFACE_DEPTH)
		for index, slat in slats do
			local height = ((index - 0.5) / SLATS - 0.5) * size.Y
			place(slat, 0, height, size.X * 0.7, 0.12, SURFACE_DEPTH * 1.5)
		end
	end

	local function setSurfaceHidden(hidden: boolean)
		local transparency = if hidden then 1 else 0
		surface.LocalTransparencyModifier = transparency
		for _, slat in slats do
			slat.LocalTransparencyModifier = transparency
		end
	end

	-- A portal without its other end is a dark, closed shutter.
	local function setLinked(linked: boolean)
		for _, slat in slats do
			slat.Color = if linked then color else color:Lerp(PortalView.FrameColor, 0.75)
		end
	end

	return { model = model, resize = resize, setSurfaceHidden = setSurfaceHidden, setLinked = setLinked }
end

return PortalLook
