--!strict
-- What one portal is made of: its ring, the disc that fills it, sparks and light.
-- They sit in Workspace, so SceneCopy also shows them inside other portals' views.

local AssetService = game:GetService("AssetService")

local PortalEnergy = require(script.Parent.PortalEnergy)
local PortalView = require(game:GetService("ReplicatedStorage").Shared.Config.PortalView)

export type PortalLook = {
	model: Model,
	-- Called on every frame while opening or closing. `scale` is 0 closed, 1 full size, and overshoots a little.
	-- `flare` is how much brighter than normal it is.
	place: (cframe: CFrame, size: Vector2, scale: number, flare: number) -> (),
	-- Hides the disc while the see-through view is shown. Only in the world, never in the copies inside views.
	setDiscHidden: (hidden: boolean) -> (),
}

local PortalLook = {}

local animations: { (time: number) -> () } = {}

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
	setUp(part)
	table.insert(animations, energy.animate)
	return part
end

-- The plain look: a flat circle drawn on an invisible part of the same size as the mesh it stands in for.
local function plainPart(slot: PortalEnergy.Slot, isRing: boolean): BasePart
	local look = if slot == "A" then PortalView.EndA else PortalView.EndB
	local part = Instance.new("Part")
	part.Transparency = 1
	setUp(part)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(1024, 1024)
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.MaxDistance = 0
	gui.Parent = part
	local circle = Instance.new("Frame")
	local across = 2 * PortalEnergy.Radius / PortalEnergy.Extent.X
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(0.5, 0.5)
	circle.Size = UDim2.fromScale(across, across)
	circle.BackgroundColor3 = look.Deep
	circle.BackgroundTransparency = if isRing then 1 else 0
	circle.BorderSizePixel = 0
	circle.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = circle
	if isRing then
		local rim = Instance.new("UIStroke")
		rim.Thickness = 22
		rim.Color = look.Body
		rim.Parent = circle
	end
	return part
end

-- Made once, before the first portal: making a mesh part waits, and a portal has to show at once.
local function makeTemplates(slot: PortalEnergy.Slot): { ring: BasePart, disc: BasePart }
	if PortalView.MovingEnergy then
		local allowed, ring, disc = pcall(function()
			return energyPart(PortalEnergy.ring(slot)), energyPart(PortalEnergy.disc(slot))
		end)
		if allowed then
			return { ring = ring, disc = disc }
		end
		warn(
			"Portals use their plain look. Allow Mesh / Image APIs in the experience's settings for the full one."
		)
	end
	return { ring = plainPart(slot, true), disc = plainPart(slot, false) }
end
local templates = { A = makeTemplates("A"), B = makeTemplates("B") }

-- One call per frame moves the energy of every portal.
function PortalLook.animate(time: number)
	for _, animate in animations do
		animate(time)
	end
end

function PortalLook.new(slot: PortalEnergy.Slot, parent: Instance): PortalLook
	local look = if slot == "A" then PortalView.EndA else PortalView.EndB
	local model = Instance.new("Model")
	model.Name = `Portal{slot}`

	local ring = templates[slot].ring:Clone()
	ring.Name = "ring"
	ring.Parent = model
	local disc = templates[slot].disc:Clone()
	disc.Name = "disc"
	disc.Parent = model
	local discGui = disc:FindFirstChildOfClass("SurfaceGui") -- only the plain look has one
	local echo = if discGui then Instance.new("Part") else ring:Clone() -- a second ring that bursts outwards on opening
	setUp(echo)
	echo.Name = "echo"
	echo.Parent = model

	local rim = Instance.new("Part") -- where the sparks and light come from
	rim.Name = "rim"
	setUp(rim)
	rim.Transparency = 1
	rim.Parent = model

	local sparks = Instance.new("ParticleEmitter")
	sparks.Shape = Enum.ParticleEmitterShape.Disc
	sparks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	sparks.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	sparks.EmissionDirection = Enum.NormalId.Front
	sparks.Rate = 26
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
	light.Shadows = false
	light.Parent = rim
	model.Parent = parent

	local function place(cframe: CFrame, size: Vector2, scale: number, flare: number)
		local stretch = math.max(scale, 0.02) * size.X / 2 / PortalEnergy.Radius
		for _, part in { ring, disc } do
			part.Size = Vector3.new(
				PortalEnergy.Extent.X * stretch,
				PortalEnergy.Extent.Y * stretch,
				PortalEnergy.Extent.Z
			)
			part.CFrame = cframe
		end
		echo.Size = ring.Size * Vector3.new(1 + 0.35 * (1 - flare), 1 + 0.35 * (1 - flare), 1)
		echo.CFrame = cframe
		echo.Transparency = if flare > 0 then 1 - flare * 0.7 else 1
		rim.Size = Vector3.new(size.X * scale, 0.1, size.Y * scale)
		rim.CFrame = cframe * CFrame.new(0, 0, -0.6) * CFrame.Angles(math.pi / 2, 0, 0)
		light.Brightness = PortalView.LightBrightness * math.min(scale, 1) * (1 + 2.5 * flare)
	end

	return {
		model = model,
		place = place,
		setDiscHidden = function(hidden)
			disc.LocalTransparencyModifier = if hidden then 1 else 0
			if discGui then
				discGui.Enabled = not hidden
			end
		end,
	}
end

return PortalLook
