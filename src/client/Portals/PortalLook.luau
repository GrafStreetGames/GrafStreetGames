--!strict
-- What one portal is made of: its ring, the disc that fills it, sparks and light.
-- They sit in Workspace, so SceneCopy also shows them inside other portals' views.

local AssetService = game:GetService("AssetService")

local PortalEnergy = require(script.Parent.PortalEnergy)
local Config = game:GetService("ReplicatedStorage").Shared.Config
local PortalView = require(Config.PortalView)
local Portals = require(Config.Portals)

export type PortalLook = {
	model: Model,
	-- Called on every frame while opening or closing. `scale` is 0 closed, 1 full size, and overshoots a little.
	-- `flare` is how much brighter than normal it is.
	place: (cframe: CFrame, size: Vector2, scale: number, flare: number) -> (),
	-- How solid the disc is: 0 while there is a view to see through. Only in the world, never in the copies inside views.
	setCover: (cover: number) -> (),
}

local PortalLook = {}

-- What to draw instead of a moving mesh inside views: the same thing, standing still. Every ViewportFrame prepares a
-- mesh again each time it changes, which cost 12 ms per frame with four views.
local stills: { [BasePart]: BasePart } = setmetatable({}, { __mode = "k" }) :: any
function PortalLook.still(part: BasePart): BasePart?
	return stills[part]
end

type Animate = (time: number) -> ()
local animations: { [PortalEnergy.Slot]: { ring: Animate, disc: Animate } } = {}

local function setUp(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

local function energyPart(energy: PortalEnergy.Energy): BasePart
	energy.animate(0)
	local part = AssetService:CreateMeshPartAsync(energy.content, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	part.DoubleSided = true
	part.Material = Enum.Material.Neon
	part.Transparency = 0.03 -- lets the points' own transparency show, which 0.01 does not at low graphics quality
	part.PivotOffset = CFrame.new(0, 0, energy.lift)
	setUp(part)
	return part
end

-- The plain look: a flat oval drawn on an invisible part of the same size as the mesh it stands in for.
local function plainPart(slot: PortalEnergy.Slot, isRing: boolean): BasePart
	local look = if slot == "A" then PortalView.EndA else PortalView.EndB
	local part = Instance.new("Part")
	part.Transparency = 1
	setUp(part)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	-- The canvas is stretched just enough that the opening is square on it, which turns a circle into the oval.
	gui.CanvasSize = Vector2.new(
		PortalEnergy.Extent.X / Portals.Size.X,
		PortalEnergy.Extent.Y / Portals.Size.Y
	) * 512
	gui.LightInfluence = 0
	gui.Brightness = 1.5
	gui.MaxDistance = 0
	gui.Parent = part
	local oval = Instance.new("Frame")
	oval.AnchorPoint = Vector2.new(0.5, 0.5)
	oval.Position = UDim2.fromScale(0.5, 0.5)
	oval.Size = UDim2.fromOffset(512, 512)
	oval.BackgroundColor3 = look.Deep
	oval.BackgroundTransparency = if isRing then 1 else 0
	oval.BorderSizePixel = 0
	oval.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = oval
	if isRing then
		local rim = Instance.new("UIStroke")
		rim.Thickness = 16
		rim.Color = look.Deep:Lerp(look.Body, 0.5)
		rim.Parent = oval
	end
	return part
end

-- Made once, before the first portal: making a mesh part waits, and a portal has to show at once.
type Template = { ring: BasePart, disc: BasePart, stillRing: BasePart?, stillDisc: BasePart? }
local function makeTemplates(slot: PortalEnergy.Slot): Template
	if PortalView.MovingEnergy then
		local allowed, template = pcall(function(): Template
			local ringEnergy, discEnergy = PortalEnergy.ring(slot), PortalEnergy.disc(slot)
			animations[slot] = { ring = ringEnergy.animate, disc = discEnergy.animate }
			return {
				ring = energyPart(ringEnergy),
				disc = energyPart(discEnergy),
				stillRing = energyPart(PortalEnergy.ring(slot)),
				stillDisc = energyPart(PortalEnergy.disc(slot)),
			}
		end)
		if allowed then
			return template
		end
		warn(
			"Portals use their plain look. Allow Mesh / Image APIs in the experience's settings for the full one."
		)
	end
	return { ring = plainPart(slot, true), disc = plainPart(slot, false) }
end
local templates = { A = makeTemplates("A"), B = makeTemplates("B") }

-- Moves the energy of every portal: end A and end B take turns, a frame each.
-- `isSeen` says which ends are on the screen, and `hasDiscs` whether any disc shows.
local turn: PortalEnergy.Slot = "A"
function PortalLook.animate(time: number, isSeen: { [string]: boolean }, hasDiscs: boolean)
	turn = if turn == "A" then "B" else "A"
	local animate = animations[turn]
	if animate and isSeen[turn] then
		animate.ring(time)
		if hasDiscs then
			animate.disc(time)
		end
	end
end

function PortalLook.new(slot: PortalEnergy.Slot, parent: Instance): PortalLook
	local look = if slot == "A" then PortalView.EndA else PortalView.EndB
	local model = Instance.new("Model")
	model.Name = `Portal{slot}`

	local template = templates[slot]
	local ring = template.ring:Clone()
	ring.Name = "ring"
	local disc = template.disc:Clone()
	disc.Name = "disc"
	if template.stillRing and template.stillDisc then
		stills[ring], stills[disc] = template.stillRing, template.stillDisc
	end
	ring.Parent = model
	disc.Parent = model
	local discGui = disc:FindFirstChildOfClass("SurfaceGui") -- only the plain look has one
	local echo: BasePart? = nil -- a second ring that bursts outwards on opening
	if not discGui then
		local burst = ring:Clone()
		burst.Name = "echo"
		burst.Archivable = false -- keeps it out of views
		burst.Parent = model
		echo = burst
	end

	local rim = Instance.new("Part") -- where the sparks and light come from
	rim.Name = "rim"
	setUp(rim)
	rim.Transparency = 1
	rim.Parent = model

	local sparks = Instance.new("ParticleEmitter")
	sparks.Shape = Enum.ParticleEmitterShape.Disc
	sparks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	sparks.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	sparks.ShapePartial = 0 -- only from the edge
	sparks.EmissionDirection = Enum.NormalId.Bottom
	sparks.Rate = 30
	sparks.Lifetime = NumberRange.new(0.3, 0.8)
	sparks.Speed = NumberRange.new(0.6, 2.6)
	sparks.SpreadAngle = Vector2.new(70, 70)
	sparks.Drag = 2
	sparks.Size =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16), NumberSequenceKeypoint.new(1, 0) })
	sparks.Color = ColorSequence.new(look.Hot, look.Body)
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Brightness = 3
	sparks.Parent = rim

	local light = Instance.new("PointLight")
	light.Color = look.Body
	light.Range = PortalView.LightRange
	light.Brightness = PortalView.LightBrightness
	light.Shadows = false
	light.Parent = rim
	local flash = light:Clone()
	flash.Name = "flash"
	flash.Parent = rim
	model.Parent = parent

	local function place(cframe: CFrame, size: Vector2, scale: number, flare: number)
		local stretch = size / Portals.Size * math.max(scale, 0.02)
		for _, part in { ring, disc } do
			part.Size = PortalEnergy.Extent * Vector3.new(stretch.X, stretch.Y, 1)
			part:PivotTo(cframe)
		end
		if echo and flare > 0 then
			local growth = 1 + 0.35 * (1 - flare)
			echo.Size = ring.Size * Vector3.new(growth, growth, 1)
			echo:PivotTo(cframe)
			echo.Transparency = 1 - flare * 0.7
		elseif echo then
			echo:Destroy()
			echo = nil
		end
		rim.Size = Vector3.new(size.X * scale, 0.1, size.Y * scale)
		rim.CFrame = cframe * CFrame.new(0, 0, -0.6) * CFrame.Angles(math.pi / 2, 0, 0)
		flash.Brightness = PortalView.LightBrightness * 2.5 * flare
	end

	return {
		model = model,
		place = place,
		setCover = function(cover)
			disc.LocalTransparencyModifier = 1 - cover
			if discGui then
				discGui.Enabled = cover > 0.5
			end
		end,
	}
end

return PortalLook
