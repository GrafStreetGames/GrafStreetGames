--!strict
-- Blocky R15-named fake Roblox player rigs (Ash / Rook) for arena practice targets.
-- Unparented, anchored, non-colliding direct-child parts facing -Z with feet at y = -3.
-- No joints, weapons, or animation code; decorative parts declare Follow = <bodyPartName>.
-- Visual rules follow docs/ART_DIRECTION.md (strong silhouette contrast, calibrated accents,
-- zero violet or pink hues, no coplanar visible faces).

local PracticeRig = {}

type HairBlock = {
	name: string,
	size: Vector3,
	pos: Vector3,
	rotDeg: Vector3?,
	useHighlight: boolean?,
}

type CharacterProfile = {
	name: string,
	label: string,
	skin: Color3,
	hairMain: Color3,
	hairHighlight: Color3,
	hairBlocks: { HairBlock },
	shirt: Color3,
	sleeves: Color3,
	vest: Color3,
	chestPlate: Color3,
	pouch: Color3,
	pants: Color3,
	pocket: Color3,
	kneePad: Color3,
	belt: Color3,
	cuff: Color3,
	shoeUpper: Color3,
	shoeSole: Color3,
	pack: Color3,
	accent: Color3,
	iris: Color3,
	brow: Color3,
	browAngle: number,
	smirkSide: number,
	hasStubble: boolean,
}

local EYE_WHITE = Color3.fromRGB(238, 240, 242)
local EYE_PUPIL = Color3.fromRGB(24, 26, 32)
local EYE_SHINE = Color3.fromRGB(252, 252, 250)
local MOUTH_COLOR = Color3.fromRGB(98, 62, 50)
local STUBBLE_COLOR = Color3.fromRGB(92, 70, 56)

local HUD_BG = Color3.fromRGB(22, 26, 32)
local HUD_TRACK = Color3.fromRGB(16, 18, 24)
local HUD_TEXT = Color3.fromRGB(236, 240, 244)
local HUD_FILL = Color3.fromRGB(255, 118, 48)

-- Index 1 -> Ash (warm streetwear amber), Index 2 -> Rook (cool techwear cyan).
local PROFILES: { CharacterProfile } = {
	{
		name = "Ash",
		label = "BOT ASH",
		skin = Color3.fromRGB(218, 174, 138),
		hairMain = Color3.fromRGB(48, 36, 30),
		hairHighlight = Color3.fromRGB(76, 56, 42),
		hairBlocks = {
			{ name = "HairCrown", size = Vector3.new(1.26, 0.28, 1.20), pos = Vector3.new(0, 2.12, 0.02) },
			{ name = "HairBack", size = Vector3.new(1.20, 0.80, 0.36), pos = Vector3.new(0, 1.66, 0.48) },
			{
				name = "HairSideL",
				size = Vector3.new(0.18, 0.56, 0.90),
				pos = Vector3.new(-0.58, 1.80, 0.04),
			},
			{ name = "HairSideR", size = Vector3.new(0.18, 0.62, 0.94), pos = Vector3.new(0.58, 1.78, 0.02) },
			{
				name = "HairBangA",
				size = Vector3.new(0.76, 0.24, 0.26),
				pos = Vector3.new(-0.16, 1.98, -0.56),
				rotDeg = Vector3.new(12, 8, -14),
				useHighlight = true,
			},
			{
				name = "HairBangB",
				size = Vector3.new(0.54, 0.22, 0.26),
				pos = Vector3.new(0.32, 2.04, -0.52),
				rotDeg = Vector3.new(8, -10, 12),
			},
		},
		shirt = Color3.fromRGB(46, 52, 64),
		sleeves = Color3.fromRGB(44, 50, 62),
		vest = Color3.fromRGB(58, 66, 58),
		chestPlate = Color3.fromRGB(74, 82, 72),
		pouch = Color3.fromRGB(42, 48, 44),
		pants = Color3.fromRGB(66, 70, 82),
		pocket = Color3.fromRGB(52, 56, 66),
		kneePad = Color3.fromRGB(38, 42, 50),
		belt = Color3.fromRGB(36, 38, 46),
		cuff = Color3.fromRGB(216, 212, 202),
		shoeUpper = Color3.fromRGB(48, 52, 62),
		shoeSole = Color3.fromRGB(228, 226, 218),
		pack = Color3.fromRGB(42, 46, 54),
		accent = Color3.fromRGB(224, 128, 40),
		iris = Color3.fromRGB(142, 88, 40),
		brow = Color3.fromRGB(42, 30, 24),
		browAngle = 8,
		smirkSide = 1,
		hasStubble = false,
	},
	{
		name = "Rook",
		label = "BOT ROOK",
		skin = Color3.fromRGB(168, 122, 92),
		hairMain = Color3.fromRGB(34, 38, 46),
		hairHighlight = Color3.fromRGB(58, 66, 78),
		hairBlocks = {
			{ name = "HairCrown", size = Vector3.new(1.24, 0.26, 1.22), pos = Vector3.new(0, 2.13, 0.04) },
			{ name = "HairBack", size = Vector3.new(1.18, 0.64, 0.34), pos = Vector3.new(0, 1.76, 0.50) },
			{
				name = "HairSideL",
				size = Vector3.new(0.16, 0.42, 0.86),
				pos = Vector3.new(-0.57, 1.88, 0.06),
			},
			{ name = "HairSideR", size = Vector3.new(0.16, 0.42, 0.86), pos = Vector3.new(0.57, 1.88, 0.06) },
			{
				name = "HairBangA",
				size = Vector3.new(0.92, 0.26, 0.44),
				pos = Vector3.new(0.02, 2.24, -0.34),
				rotDeg = Vector3.new(-14, 0, 5),
				useHighlight = true,
			},
			{
				name = "HairBangB",
				size = Vector3.new(0.64, 0.20, 0.42),
				pos = Vector3.new(-0.14, 2.30, -0.02),
				rotDeg = Vector3.new(-8, 6, -6),
			},
		},
		shirt = Color3.fromRGB(148, 156, 168),
		sleeves = Color3.fromRGB(138, 146, 158),
		vest = Color3.fromRGB(38, 44, 54),
		chestPlate = Color3.fromRGB(52, 60, 72),
		pouch = Color3.fromRGB(34, 38, 48),
		pants = Color3.fromRGB(44, 50, 62),
		pocket = Color3.fromRGB(64, 72, 84),
		kneePad = Color3.fromRGB(34, 38, 48),
		belt = Color3.fromRGB(32, 36, 44),
		cuff = Color3.fromRGB(38, 44, 54),
		shoeUpper = Color3.fromRGB(40, 44, 54),
		shoeSole = Color3.fromRGB(224, 230, 234),
		pack = Color3.fromRGB(40, 46, 56),
		accent = Color3.fromRGB(70, 206, 214),
		iris = Color3.fromRGB(78, 148, 172),
		brow = Color3.fromRGB(28, 30, 38),
		browAngle = 4,
		smirkSide = -1,
		hasStubble = true,
	},
}

local function makePart(
	model: Model,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	queryable: boolean,
	castShadow: boolean,
	transparency: number?,
	follow: string?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = queryable
	part.CastShadow = castShadow
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if transparency then
		part.Transparency = transparency
	end
	if follow then
		part:SetAttribute("Follow", follow)
	end
	part.Parent = model
	return part
end

local function makeFrame(
	parent: Instance,
	name: string,
	pos: UDim2,
	size: UDim2,
	color: Color3,
	transparency: number?,
	rotation: number?,
	cornerRadius: number?
): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = pos
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency or 0
	frame.BorderSizePixel = 0
	if rotation then
		frame.Rotation = rotation
	end
	if cornerRadius then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, cornerRadius)
		corner.Parent = frame
	end
	frame.Parent = parent
	return frame
end

local function buildFace(head: BasePart, profile: CharacterProfile)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "FaceGui"
	gui.Face = Enum.NormalId.Front
	gui.AlwaysOnTop = false
	gui.ClipsDescendants = true
	gui.LightInfluence = 0.35
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(128, 128)
	gui.Parent = head

	for _, side in { -1, 1 } do
		local x = 0.5 + side * 0.21
		makeFrame(
			gui,
			"Brow",
			UDim2.fromScale(x, 0.34),
			UDim2.fromOffset(30, 7),
			profile.brow,
			0,
			side * profile.browAngle,
			2
		)
		local eye =
			makeFrame(gui, "EyeWhite", UDim2.fromScale(x, 0.48), UDim2.fromOffset(22, 22), EYE_WHITE, 0, 0, 5)
		local iris = makeFrame(
			eye,
			"Iris",
			UDim2.fromScale(0.5, 0.54),
			UDim2.fromOffset(14, 15),
			profile.iris,
			0,
			0,
			4
		)
		makeFrame(iris, "Pupil", UDim2.fromScale(0.5, 0.52), UDim2.fromOffset(8, 9), EYE_PUPIL, 0, 0, 3)
		makeFrame(
			eye,
			"Catchlight",
			UDim2.fromScale(0.66, 0.30),
			UDim2.fromOffset(5, 5),
			EYE_SHINE,
			0.08,
			0,
			3
		)
	end

	-- Subtle nose bridge shadow and confident slight smirk.
	makeFrame(gui, "Nose", UDim2.fromScale(0.5, 0.62), UDim2.fromOffset(6, 10), MOUTH_COLOR, 0.72, 0, 2)
	makeFrame(
		gui,
		"Mouth",
		UDim2.fromScale(0.5 + profile.smirkSide * 0.02, 0.77),
		UDim2.fromOffset(30, 5),
		MOUTH_COLOR,
		0.1,
		-profile.smirkSide * 7,
		3
	)
	makeFrame(
		gui,
		"SmirkCorner",
		UDim2.fromScale(0.5 + profile.smirkSide * 0.13, 0.755),
		UDim2.fromOffset(9, 4),
		MOUTH_COLOR,
		0.25,
		-profile.smirkSide * 28,
		2
	)

	if profile.hasStubble then
		makeFrame(
			gui,
			"JawShade",
			UDim2.fromScale(0.5, 0.89),
			UDim2.fromOffset(84, 22),
			STUBBLE_COLOR,
			0.78,
			0,
			8
		)
	end
end

local function buildBackEmblem(pack: BasePart, accent: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PackEmblem"
	gui.Face = Enum.NormalId.Back
	gui.AlwaysOnTop = false
	gui.ClipsDescendants = true
	gui.LightInfluence = 0.2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(96, 64)
	gui.Parent = pack

	makeFrame(gui, "TopStripe", UDim2.fromScale(0.5, 0.26), UDim2.fromOffset(62, 8), accent, 0, 0, 2)
	makeFrame(gui, "MidBar", UDim2.fromScale(0.5, 0.48), UDim2.fromOffset(40, 5), EYE_WHITE, 0.2, 0, 2)
	makeFrame(gui, "LowPip", UDim2.fromScale(0.5, 0.68), UDim2.fromOffset(22, 6), accent, 0.1, 0, 2)
end

local function buildBillboard(head: BasePart, labelText: string, accent: Color3)
	local gui = Instance.new("BillboardGui")
	gui.Name = "StatusGui"
	gui.Size = UDim2.fromOffset(82, 22)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.50, 0)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = 180
	gui.ResetOnSpawn = false
	gui.Parent = head

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = HUD_BG
	panel.BackgroundTransparency = 0.2
	panel.BorderSizePixel = 0
	panel.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 3)
	corner.Parent = panel

	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Thickness = 1
	stroke.Transparency = 0.45
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = panel

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.Size = UDim2.new(1, -6, 0, 12)
	nameLabel.Position = UDim2.fromOffset(3, 1)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = labelText
	nameLabel.TextColor3 = HUD_TEXT
	nameLabel.TextSize = 10
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextXAlignment = Enum.TextXAlignment.Center
	nameLabel.TextYAlignment = Enum.TextYAlignment.Center
	nameLabel.Parent = panel

	local track = Instance.new("Frame")
	track.Name = "HealthTrack"
	track.Size = UDim2.new(1, -6, 0, 3)
	track.Position = UDim2.new(0, 3, 1, -5)
	track.BackgroundColor3 = HUD_TRACK
	track.BorderSizePixel = 0
	track.Parent = panel

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = HUD_FILL
	fill.BorderSizePixel = 0
	fill.Parent = track
end

function PracticeRig.create(index: number): Model
	local profile = if math.floor(index) % 2 == 1 then PROFILES[1] else PROFILES[2]

	local model = Instance.new("Model")
	model.Name = profile.name
	model:SetAttribute("CombatTarget", true)

	-- Invisible, non-queryable PrimaryPart at origin (feet exactly y = -3.00).
	local root = makePart(
		model,
		"HumanoidRootPart",
		Vector3.new(2, 2, 1),
		CFrame.new(0, 0, 0),
		profile.belt,
		Enum.Material.SmoothPlastic,
		false,
		false,
		1
	)
	model.PrimaryPart = root

	-- 15 standard queryable R15 parts (facing -Z, head center y = 1.55, foot bottom y = -3.00).
	makePart(
		model,
		"LowerTorso",
		Vector3.new(1.92, 0.50, 0.98),
		CFrame.new(0, -0.45, 0),
		profile.pants,
		Enum.Material.Fabric,
		true,
		true
	)
	makePart(
		model,
		"UpperTorso",
		Vector3.new(2.04, 1.22, 1.04),
		CFrame.new(0, 0.41, 0),
		profile.shirt,
		Enum.Material.Fabric,
		true,
		true
	)
	local head = makePart(
		model,
		"Head",
		Vector3.new(1.14, 1.06, 1.08),
		CFrame.new(0, 1.55, 0),
		profile.skin,
		Enum.Material.SmoothPlastic,
		true,
		true
	)

	for _, entry in { { side = -1, tag = "Left" }, { side = 1, tag = "Right" } } do
		local s = entry.side
		local t = entry.tag
		local upperArm = `{t}UpperArm`
		local lowerArm = `{t}LowerArm`
		local upperLeg = `{t}UpperLeg`
		local lowerLeg = `{t}LowerLeg`
		local footName = `{t}Foot`

		makePart(
			model,
			upperArm,
			Vector3.new(0.84, 0.88, 0.88),
			CFrame.new(s * 1.48, 0.56, 0),
			profile.sleeves,
			Enum.Material.Fabric,
			true,
			true
		)
		makePart(
			model,
			lowerArm,
			Vector3.new(0.80, 0.80, 0.84),
			CFrame.new(s * 1.48, -0.28, -0.02),
			profile.sleeves,
			Enum.Material.Fabric,
			true,
			true
		)
		makePart(
			model,
			`{t}Hand`,
			Vector3.new(0.76, 0.34, 0.78),
			CFrame.new(s * 1.48, -0.85, -0.04),
			profile.skin,
			Enum.Material.SmoothPlastic,
			true,
			true
		)
		makePart(
			model,
			upperLeg,
			Vector3.new(0.92, 0.98, 0.96),
			CFrame.new(s * 0.50, -1.19, 0),
			profile.pants,
			Enum.Material.Fabric,
			true,
			true
		)
		makePart(
			model,
			lowerLeg,
			Vector3.new(0.88, 0.96, 0.92),
			CFrame.new(s * 0.50, -2.16, 0),
			profile.pants,
			Enum.Material.Fabric,
			true,
			true
		)
		makePart(
			model,
			footName,
			Vector3.new(0.92, 0.36, 1.18),
			CFrame.new(s * 0.50, -2.82, -0.10),
			profile.shoeUpper,
			Enum.Material.SmoothPlastic,
			true,
			true
		)

		-- Extra sleeve, cuff, cargo pocket, knee pad, and sneaker overlays (Follow = body part).
		makePart(
			model,
			`ShoulderPatch{t}`,
			Vector3.new(0.10, 0.30, 0.54),
			CFrame.new(s * 1.90, 0.68, 0),
			profile.accent,
			Enum.Material.SmoothPlastic,
			false,
			false,
			nil,
			upperArm
		)
		makePart(
			model,
			`WristCuff{t}`,
			Vector3.new(0.88, 0.18, 0.92),
			CFrame.new(s * 1.48, -0.56, -0.02),
			profile.cuff,
			Enum.Material.SmoothPlastic,
			false,
			false,
			nil,
			lowerArm
		)
		makePart(
			model,
			`CargoPocket{t}`,
			Vector3.new(0.12, 0.44, 0.56),
			CFrame.new(s * 0.97, -1.24, 0.02),
			profile.pocket,
			Enum.Material.Fabric,
			false,
			false,
			nil,
			upperLeg
		)
		makePart(
			model,
			`KneePad{t}`,
			Vector3.new(0.64, 0.34, 0.12),
			CFrame.new(s * 0.50, -1.86, -0.49),
			profile.kneePad,
			Enum.Material.SmoothPlastic,
			false,
			false,
			nil,
			lowerLeg
		)
		makePart(
			model,
			`SneakerSole{t}`,
			Vector3.new(1.00, 0.13, 1.26),
			CFrame.new(s * 0.50, -2.925, -0.10),
			profile.shoeSole,
			Enum.Material.SmoothPlastic,
			false,
			false,
			nil,
			footName
		)
		makePart(
			model,
			`SneakerToe{t}`,
			Vector3.new(0.98, 0.12, 0.28),
			CFrame.new(s * 0.50, -2.74, -0.58),
			profile.accent,
			Enum.Material.SmoothPlastic,
			false,
			false,
			nil,
			footName
		)
	end

	-- Sculpted blocky hair (6 parts, Follow = "Head").
	for _, block in profile.hairBlocks do
		local cf = CFrame.new(block.pos)
		if block.rotDeg then
			cf *= CFrame.fromOrientation(
				math.rad(block.rotDeg.X),
				math.rad(block.rotDeg.Y),
				math.rad(block.rotDeg.Z)
			)
		end
		local color = if block.useHighlight then profile.hairHighlight else profile.hairMain
		makePart(
			model,
			block.name,
			block.size,
			cf,
			color,
			Enum.Material.SmoothPlastic,
			false,
			true,
			nil,
			"Head"
		)
	end

	-- Streetwear jacket collar, tactical vest, pouches, straps, and rear pack (9 parts, Follow = "UpperTorso").
	makePart(
		model,
		"JacketCollarBack",
		Vector3.new(1.36, 0.24, 0.36),
		CFrame.new(0, 1.04, 0.42),
		profile.vest,
		Enum.Material.Fabric,
		false,
		true,
		nil,
		"UpperTorso"
	)
	makePart(
		model,
		"VestBody",
		Vector3.new(2.16, 0.90, 1.18),
		CFrame.new(0, 0.34, 0),
		profile.vest,
		Enum.Material.Fabric,
		false,
		true,
		nil,
		"UpperTorso"
	)
	makePart(
		model,
		"ChestRigFront",
		Vector3.new(1.44, 0.48, 0.14),
		CFrame.new(0, 0.42, -0.62),
		profile.chestPlate,
		Enum.Material.SmoothPlastic,
		false,
		false,
		nil,
		"UpperTorso"
	)
	makePart(
		model,
		"ChestAccentBar",
		Vector3.new(1.56, 0.14, 0.08),
		CFrame.new(0, 0.56, -0.69),
		profile.accent,
		Enum.Material.SmoothPlastic,
		false,
		false,
		nil,
		"UpperTorso"
	)
	for _, s in { -1, 1 } do
		local tag = if s == -1 then "Left" else "Right"
		makePart(
			model,
			`ChestPouch{tag}`,
			Vector3.new(0.44, 0.28, 0.16),
			CFrame.new(s * 0.44, 0.00, -0.63),
			profile.pouch,
			Enum.Material.Fabric,
			false,
			false,
			nil,
			"UpperTorso"
		)
		makePart(
			model,
			`ShoulderStrap{tag}`,
			Vector3.new(0.30, 0.36, 1.24),
			CFrame.new(s * 0.66, 0.88, 0),
			profile.pouch,
			Enum.Material.SmoothPlastic,
			false,
			false,
			nil,
			"UpperTorso"
		)
	end
	local pack = makePart(
		model,
		"BackPack",
		Vector3.new(1.32, 0.82, 0.30),
		CFrame.new(0, 0.36, 0.69),
		profile.pack,
		Enum.Material.Fabric,
		false,
		true,
		nil,
		"UpperTorso"
	)

	-- Utility belt & accent buckle (2 parts, Follow = "LowerTorso").
	makePart(
		model,
		"UtilityBelt",
		Vector3.new(2.04, 0.18, 1.10),
		CFrame.new(0, -0.42, 0),
		profile.belt,
		Enum.Material.SmoothPlastic,
		false,
		false,
		nil,
		"LowerTorso"
	)
	makePart(
		model,
		"BeltBuckle",
		Vector3.new(0.34, 0.22, 0.10),
		CFrame.new(0, -0.42, -0.58),
		profile.accent,
		Enum.Material.Metal,
		false,
		false,
		nil,
		"LowerTorso"
	)

	-- Disabled Humanoid for server/caller-driven combat targets.
	local humanoid = Instance.new("Humanoid")
	humanoid.EvaluateStateMachine = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.Parent = model

	buildFace(head, profile)
	buildBackEmblem(pack, profile.accent)
	buildBillboard(head, profile.label, profile.accent)

	return model
end

return PracticeRig
