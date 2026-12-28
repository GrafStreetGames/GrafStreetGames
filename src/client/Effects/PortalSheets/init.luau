--!strict
-- The liquid sheet on every wall that takes a portal (tag Portals.WallTag), used or not, so a player can see where
-- portals go. Cosmetic only: no collision, no queries, no effect on placement, travel or shots.
--
-- Far panels of one size share a few moving meshes, so their cost does not grow with their number. The nearest few,
-- the one aimed at and those with portals on them get a mesh of their own, in which the portals open.
--
-- Needs "Allow Mesh / Image APIs" (Game Settings, Security) in a published game. Without it the plain look shows.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.PortalSurface)
local Grid = require(script.Grid)
local Liquid = require(script.Liquid)
local Placement = require(ReplicatedStorage.Simulation.Portals.Placement)
local Plain = require(script.Plain)
local PortalHosts = require(ReplicatedStorage.Shared.PortalHosts)
local PortalMath = require(ReplicatedStorage.Shared.PortalMath)
local PortalPad = require(ReplicatedStorage.Shared.PortalPad)
local PortalRegistry = require(ReplicatedStorage.Shared.PortalRegistry)
local PortalView = require(ReplicatedStorage.Shared.Config.PortalView)
local Portals = require(ReplicatedStorage.Shared.Config.Portals)
local portalState = require(ReplicatedStorage.Shared.PortalState)

-- A portal on a panel, from the shot that opens it until the liquid has run back in.
type Mark = {
	hole: Grid.Hole,
	part: BasePart,
	count: any, -- PlacedCount when it appeared
	born: number, -- when the shot lands
	fullA: number,
	fullB: number,
	-- How far the wave from the hit runs: to the farthest corner, and how long that takes.
	reach: number,
	waveTime: number,
	closed: number?,
	from: number, -- how open it was when it began to close
}

-- One pad: a single wall part, or the joined flat pieces of a bent one.
type Panel = {
	-- The pad's first piece, which the sheet follows if it moves.
	anchor: BasePart,
	pieces: { PortalPad.Piece },
	wallColors: { Color3 },
	shape: PortalPad.Shape,
	-- Where the raking light and the spill stand: the pad's middle, or on a long pad the stretch nearest the player.
	focus: CFrame,
	focusGoal: CFrame,
	-- Sheet space: right and up as seen from the front, Z out of the wall, origin on the wall's face.
	frame: CFrame,
	-- The same seen from the anchor, so that the sheet rides a moving part.
	offset: CFrame,
	anchorAt: CFrame,
	lines: { { part: Part, offset: CFrame } },
	width: number,
	height: number,
	size: string,
	variant: number,
	-- Too little free space in front for a portal ever to fit.
	blocked: boolean,
	folder: Folder,
	far: MeshPart?,
	plain: { Plain.Plain }?,
	marks: { Mark },
	holes: { Grid.Hole },
	pulses: { Grid.Pulse },
	-- A portal is opening or closing, so it is drawn every frame.
	busy: boolean,
	-- -1 refused, 0 at rest, 1 aimed at with a portal ready.
	aim: number,
	goal: number,
	-- How far this panel's own clock has run ahead of the shared one.
	ahead: number,
	distance: number,
	-- On screen. A sheet nobody sees is not moved.
	seen: boolean,
	slot: Slot?,
}

type Slot = {
	-- Detailed slots have veins and a raking light; the others only carry panels with portals.
	detailed: boolean,
	size: string,
	grid: Grid.Grid,
	part: MeshPart,
	look: SurfaceAppearance,
	-- Shown instead of `look` while aimed at: the same texture on a faster clock.
	liveLook: SurfaceAppearance?,
	rake: Part?,
	rakeLight: SpotLight?,
	panel: Panel?,
}

type Variants = { grids: { Grid.Grid }, panels: number }

local BASE = CFrame.new(0, 0, Config.BASE)

local folder: Folder
-- One moving texture for every sheet at rest and one for the sheet aimed at, and the same pair in soft tones for
-- tall pads.
type Textures = { calm: Liquid.Liquid, live: Liquid.Liquid, broad: Liquid.Liquid, broadLive: Liquid.Liquid }
local textures: Textures? = nil
-- Which of them is being redrawn.
local drawing: Liquid.Liquid? = nil
local drawingAt = 0
-- Single-colour images for roughness and metalness.
local finish: { roughness: EditableImage, metalness: EditableImage }? = nil
local plainOnly = false

local panels: { [BasePart]: Panel } = {} -- by first piece
local byPart: { [BasePart]: Panel } = {}
-- Parts of bent pads waiting to be put together: all of a pad's pieces can arrive in one go.
local waiting: { [BasePart]: boolean } = {}
local panelCount = 0
local sizes: { [string]: Variants } = {}
local sizeList: { Variants } = {}
local slots: { Slot } = {}
local spills: { { home: Part, light: PointLight, panel: Panel? } } = {}

local clock = 0
local pickTimer, aimTimer, plainTimer = math.huge, 0, 0
local frameCount = 0
local detailTurn, occupiedTurn, farTurn = 0, 0, 0
-- Turns to skip after drawing a large mesh.
local owed = 0
local building = false
local aimed: Panel? = nil

local calm, low = false, false
-- Real time for the portals' openings, which reduced motion does not slow.
local now = 0
-- Portals that stand when the sheets start appear without a wave.
local started = false

local PortalSheets = {}

local function cosmetic(name: string, parent: Instance?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Archivable = false
	part.Parent = parent
	return part
end

local function solidImage(level: number): EditableImage
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(4, 4) })
	assert(image, "no memory left for a portal image")
	image:DrawRectangle(
		Vector2.zero,
		image.Size,
		Color3.new(level, level, level),
		0,
		Enum.ImageCombineType.Overwrite
	)
	return image
end

-- Yields.
local function sheetLook(liquid: Liquid.Liquid): SurfaceAppearance
	local surface = assert(finish, "the finish is made first")
	local look = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = Content.fromObject(liquid.image),
		EmissiveMask = Content.fromObject(liquid.image),
		RoughnessMap = Content.fromObject(surface.roughness),
		MetalnessMap = Content.fromObject(surface.metalness),
	})
	look.AlphaMode = Enum.AlphaMode.Overlay
	look.EmissiveTint = Config.EMISSIVE
	look.EmissiveStrength = Config.GLOW_IDLE
	return look
end

-- Yields.
local function newSlot(panel: Panel, detailed: boolean): Slot
	local grid = Grid.new(
		panel.shape,
		if detailed then Config.NEAR_CELL else Config.FAR_CELL,
		if detailed then Config.NEAR_POINTS else Config.FAR_POINTS
	)
	local part = Grid.part(grid, "Sheet")
	Grid.addTint(grid)
	local maps = assert(textures, "the textures are made first")
	local broad = grid.scale > 1
	local look = sheetLook(if broad then maps.broad else maps.calm)
	look.Parent = part
	local liveLook: SurfaceAppearance? = nil
	local rake: Part? = nil
	local rakeLight: SpotLight? = nil
	if detailed then
		liveLook = sheetLook(if broad then maps.broadLive else maps.live)

		local home = cosmetic("Rake")
		home.Transparency = 1
		home.Size = Vector3.one * 0.2
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Color = Config.RAKE_COLOR
		light.Range = Config.RAKE_RANGE
		light.Angle = Config.RAKE_ANGLE
		light.Shadows = false
		light.Parent = home
		rake, rakeLight = home, light
	end
	return {
		detailed = detailed,
		size = panel.size,
		grid = grid,
		part = part,
		look = look,
		liveLook = liveLook,
		rake = rake,
		rakeLight = rakeLight,
		panel = nil,
	}
end

-- The shared sheet stays until a mesh of its own is on screen, so the wall is never bare.
local function showFar(panel: Panel)
	if panel.far then
		local slot = panel.slot
		panel.far.Parent = if slot and slot.part.Parent then nil else panel.folder
	end
end

local function release(slot: Slot)
	local panel = slot.panel
	slot.panel = nil
	slot.part.Parent = nil
	if slot.grid.tint then
		slot.grid.tint.part.Parent = nil
	end
	if slot.rake then
		slot.rake.Parent = nil
	end
	if panel then
		panel.slot = nil
		showFar(panel)
	end
end

local function destroySlot(slot: Slot)
	release(slot)
	slot.part:Destroy()
	if slot.rake then
		slot.rake:Destroy()
	end
	slot.grid.mesh:Destroy()
	if slot.grid.tint then
		slot.grid.tint.part:Destroy()
		slot.grid.tint.mesh:Destroy()
	end
end

local function draw(slot: Slot, panel: Panel)
	local t = clock + panel.ahead
	local live = math.max(panel.aim, 0)
	local fade = math.clamp(1 - (panel.distance - 20) / (Config.DETAIL_DISTANCE - 20), 0, 1)
	local relief = Config.RELIEF_FAR + (Config.RELIEF_IDLE - Config.RELIEF_FAR) * fade
	relief += (Config.RELIEF_LIVE - Config.RELIEF_IDLE) * live
	if calm then
		relief *= Config.CALM_RELIEF
	end
	local holes = if #panel.holes > 0 then panel.holes else nil
	local pulses = if #panel.pulses > 0 then panel.pulses else nil
	Grid.flow(slot.grid, t, relief, panel.variant, holes, pulses)
	local tint = slot.grid.tint
	if tint then
		tint.part.Parent = if holes or pulses then panel.folder else nil
	end
	local glow = Config.GLOW_IDLE + (Config.GLOW_LIVE - Config.GLOW_IDLE) * live
	if panel.blocked then
		glow = Config.GLOW_REFUSED
	elseif panel.aim < 0 then
		glow += (Config.GLOW_IDLE - Config.GLOW_REFUSED) * panel.aim
	end
	if slot.grid.scale > 1 then
		glow *= Config.BROAD_GLOW
	end
	slot.look.EmissiveStrength = glow
	-- A panel with a portal keeps the calm one, so the opening stays the busiest thing on it.
	local lively = panel.aim > 0 and #panel.marks == 0
	local liveLook = slot.liveLook
	if liveLook then
		liveLook.EmissiveStrength = glow
		liveLook.Parent = if lively then slot.part else nil
		slot.look.Parent = if lively then nil else slot.part
	end
	if slot.rakeLight then
		slot.rakeLight.Brightness = if low then 0 else Config.RAKE_BRIGHTNESS * fade * (1 + live)
	end
end

local function place(slot: Slot, panel: Panel)
	slot.part.CFrame = panel.frame * BASE
	if slot.grid.tint then
		slot.grid.tint.part.CFrame = panel.frame * BASE
	end
	if slot.rake then
		slot.rake.CFrame = CFrame.lookAt(
			panel.focus:PointToWorldSpace(Config.RAKE_OFFSET),
			panel.focus.Position,
			panel.focus.UpVector
		)
	end
end

local function claim(slot: Slot, panel: Panel)
	release(slot)
	slot.panel = panel
	panel.slot = slot
	place(slot, panel)
	if slot.rake then
		slot.rake.Parent = panel.folder
	end
	draw(slot, panel)
	slot.part.Parent = panel.folder
	showFar(panel)
end

local function plainLook(panel: Panel): { Plain.Plain }
	local looks = {}
	for _, piece in panel.pieces do
		table.insert(looks, Plain.new(piece.part, piece.frame.ZVector, panel.variant * 2.1, panel.folder))
	end
	return looks
end

-- Makes what a panel is missing without stalling the frame: its size's shared meshes, then its far sheet.
local function build()
	local maps = textures
	if building or not maps then
		return
	end
	building = true
	task.spawn(function()
		local ok, problem = pcall(function()
			for anchor, panel in panels do
				if panel.far then
					continue
				end
				local variants = sizes[panel.size]
				if not variants then
					variants = { grids = {}, panels = 0 }
					local large = panel.width * panel.height > Config.LARGE_AREA
					for index = 1, if large then 1 else Config.VARIANTS do
						variants.grids[index] = Grid.new(panel.shape, Config.FAR_CELL, Config.FAR_POINTS)
						Grid.flow(variants.grids[index], clock, Config.RELIEF_FAR, index - 1)
					end
					sizes[panel.size] = variants
					table.insert(sizeList, variants)
				end
				local far = Grid.part(variants.grids[panel.variant % #variants.grids + 1], "FarSheet")
				far.CFrame = panel.frame * BASE
				local look = sheetLook(maps.calm)
				if Grid.scale(panel.height) > 1 then
					look:Destroy()
					look = sheetLook(maps.broad)
					look.EmissiveStrength = Config.GLOW_IDLE * Config.BROAD_GLOW
				end
				look.Parent = far
				if panels[anchor] == panel then
					panel.far = far
					showFar(panel)
				else
					far:Destroy()
				end
			end
		end)
		building = false
		if not ok then
			warn(`Portal sheets use the plain look for new walls: {problem}`)
			for _, panel in panels do
				if not panel.far and not panel.plain then
					panel.plain = plainLook(panel)
				end
			end
		end
	end)
end

local function removePanel(panel: Panel)
	panels[panel.anchor] = nil
	if panel.slot then
		release(panel.slot)
	end
	if panel.far then
		panel.far:Destroy()
	end
	for index, piece in panel.pieces do
		byPart[piece.part] = nil
		piece.part.Color = panel.wallColors[index]
	end
	panel.folder:Destroy()
	if aimed == panel then
		aimed = nil
	end
end

-- Puts up the sheet of the pad that `part` belongs to, over any it had.
local function makePanel(part: BasePart)
	local pieces = PortalPad.pieces(part)
	for _, piece in pieces do
		local old = byPart[piece.part]
		if old then
			removePanel(old)
		end
	end
	local shape = PortalPad.shape(pieces)
	local anchor = pieces[1].part
	local width, height = shape.width, shape.height
	if width < Portals.Size.X or height < Portals.Size.Y - Portals.FloorSnap then
		return -- no portal fits, so nothing invites one
	end
	local frame = shape.frame
	local holder = Instance.new("Folder")
	holder.Name = "PortalSheet"
	holder.Archivable = false
	holder.Parent = folder
	panelCount += 1
	local blocked = false
	for _, piece in pieces do
		local clear = piece.part:GetAttribute("ClearDepth")
		blocked = blocked or (type(clear) == "number" and clear < Portals.Clearance)
	end
	local panel: Panel = {
		anchor = anchor,
		pieces = pieces,
		wallColors = {},
		shape = shape,
		focus = frame,
		focusGoal = frame,
		frame = frame,
		offset = anchor.CFrame:ToObjectSpace(frame),
		anchorAt = anchor.CFrame,
		lines = {},
		width = width,
		height = height,
		size = shape.key,
		variant = (panelCount - 1) % Config.VARIANTS,
		blocked = blocked,
		folder = holder,
		far = nil,
		plain = nil,
		marks = {},
		holes = {},
		pulses = {},
		busy = false,
		aim = 0,
		goal = 0,
		ahead = 0,
		distance = math.huge,
		seen = true,
		slot = nil,
	}
	panels[anchor] = panel

	-- One thin pale line round the sheet, and a small mark off each corner.
	local thick, long = Config.EDGE_LINE, Config.MARK_LENGTH
	local function line(piece: PortalPad.Piece, x: number, y: number, size: Vector3)
		local edge = cosmetic("Edge")
		edge.Material = Enum.Material.Neon
		edge.Color = Config.EDGE_COLOR
		edge.Size = size
		local at = piece.frame * CFrame.new(x, y, Config.EDGE_LINE_OFFSET - thick / 2)
		edge.CFrame = at
		edge.Parent = holder
		table.insert(panel.lines, { part = edge, offset = frame:ToObjectSpace(at) })
	end
	for index, piece in pieces do
		byPart[piece.part] = panel
		panel.wallColors[index] = piece.part.Color
		piece.part.Color = Config.PLAIN_WALL
		local half = piece.width / 2
		-- At a joint the two lines end on each other; at the pad's own ends they cover the corner.
		local left = if index == 1 then thick else 0
		local right = if index == #pieces then thick else 0
		for _, side in { -1, 1 } do
			line(
				piece,
				(right - left) / 2,
				side * (height + thick) / 2,
				Vector3.new(piece.width + left + right, thick, thick)
			)
		end
		for _, side in { -1, 1 } do
			if (side == -1 and index > 1) or (side == 1 and index < #pieces) then
				continue
			end
			line(piece, side * (half + thick / 2), 0, Vector3.new(thick, height, thick))
			local outX, outY = half + Config.MARK_GAP, height / 2 + Config.MARK_GAP
			for _, other in { -1, 1 } do
				line(piece, side * (outX - long / 2), other * outY, Vector3.new(long, thick, thick))
				line(piece, side * outX, other * (outY - long / 2), Vector3.new(thick, long, thick))
			end
		end
	end
	if plainOnly then
		panel.plain = plainLook(panel)
	end
	pickTimer = math.huge
end

local function addPanel(anchor: Instance)
	if not anchor:IsA("BasePart") or byPart[anchor] or not anchor:IsDescendantOf(Workspace) then
		return
	end
	if anchor:GetAttribute("Pad") == nil then
		makePanel(anchor)
	else
		waiting[anchor] = true
	end
end

local function removePart(anchor: Instance)
	waiting[anchor :: BasePart] = nil
	local panel = byPart[anchor :: BasePart]
	if not panel then
		return
	end
	removePanel(panel)
	-- The rest of a bent pad goes up again without this piece.
	for _, piece in panel.pieces do
		if piece.part ~= anchor then
			waiting[piece.part] = true
		end
	end
end

local function gather()
	while next(waiting) do
		local part = next(waiting) :: BasePart
		if part:IsDescendantOf(Workspace) and CollectionService:HasTag(part, Portals.WallTag) then
			for _, piece in PortalPad.pieces(part) do
				waiting[piece.part] = nil
			end
			makePanel(part)
		end
		waiting[part] = nil
	end
end

-- Carries the sheets of parts that have moved. The plain look is drawn on the part and follows by itself.
local function follow()
	for _, panel in panels do
		local at = panel.anchor.CFrame
		if at == panel.anchorAt then
			continue
		end
		panel.anchorAt = at
		panel.frame = at * panel.offset
		panel.focus, panel.focusGoal = panel.frame, panel.frame
		for _, piece in panel.pieces do
			piece.frame = PortalPad.frameOf(piece.part)
		end
		if panel.far then
			panel.far.CFrame = panel.frame * BASE
		end
		for _, line in panel.lines do
			line.part.CFrame = panel.frame * line.offset
		end
		if panel.slot then
			place(panel.slot, panel)
		end
		for _, spill in spills do
			if spill.panel == panel then
				spill.home.CFrame = panel.frame * CFrame.new(Config.SPILL_OFFSET)
			end
		end
	end
end

-- The streak of the shot, from the shooter to where the portal is about to open.
local function fire(part: BasePart, to: Vector3)
	local owner = part:GetAttribute("OwnerId")
	local from: Vector3? = nil
	local camera = Workspace.CurrentCamera
	if owner == Players.LocalPlayer.UserId and camera then
		from = camera.CFrame:PointToWorldSpace(Vector3.new(0.9, -0.8, -2.5))
	elseif type(owner) == "number" then
		local player = Players:GetPlayerByUserId(owner)
		local character = if player then player.Character else nil
		local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		from = if root then root.Position else nil
	end
	if not from or (to - from).Magnitude < 1 then
		return
	end
	local look = if part:GetAttribute("Slot") == "B" then PortalView.EndB else PortalView.EndA
	local streak = cosmetic("PortalShot")
	streak.Material = Enum.Material.Neon
	streak.Color = look.Body
	local start, way = from, to - from
	local began = now
	local connection: RBXScriptConnection
	local function move()
		local along = (now - began) / PortalView.ShotTime
		local head, tail = math.min(along, 1), math.clamp(along - 0.6, 0, 1)
		if tail >= 1 then
			connection:Disconnect()
			streak:Destroy()
			return
		end
		local length = way.Magnitude * math.max(head - tail, 0.01)
		streak.Size = Vector3.new(PortalView.ShotWidth, PortalView.ShotWidth, length)
		streak.CFrame = CFrame.lookAt(start + way * ((head + tail) / 2), to)
	end
	connection = RunService.PreRender:Connect(move)
	move()
	streak.Parent = folder
end

local function smooth(value: number): number
	return value * value * (3 - 2 * value)
end

-- Where the portals are on each panel, and how far each has opened or closed.
local function findHoles()
	local placed = PortalRegistry.getPlaced()
	for _, panel in panels do
		local found: { [Mark]: boolean } = {}
		for _, portal in placed do
			-- Where on the flat sheet: along the pad to the piece the portal is on, and up.
			local at: Vector3? = nil
			for _, piece in panel.pieces do
				local on = piece.frame:PointToObjectSpace(portal.cframe.Position)
				if
					math.abs(on.Z) < 0.3
					and math.abs(on.X) < piece.width / 2
					and math.abs(on.Y) < piece.height / 2
					and portal.cframe.LookVector:Dot(piece.frame.ZVector) > 0.99
				then
					at = Vector3.new(piece.s + piece.width / 2 + on.X - panel.width / 2, on.Y, 0)
					break
				end
			end
			if at then
				local count = portal.part:GetAttribute("PlacedCount")
				local mark: Mark? = nil
				for _, other in panel.marks do
					if other.part == portal.part and other.count == count and not other.closed then
						mark = other
						break
					end
				end
				if not mark then
					local farX = panel.width / 2 + math.abs(at.X)
					local farY = panel.height / 2 + math.abs(at.Y)
					local made: Mark = {
						hole = {
							x = at.X,
							y = at.Y,
							a = 0,
							b = 0,
							slot = if portal.part:GetAttribute("Slot") == "B" then 2 else 1,
							strength = 0,
						},
						part = portal.part,
						count = count,
						born = if started then now + PortalView.ShotTime else now - 100,
						fullA = portal.size.X / 2 + Config.HOLE_MARGIN,
						fullB = portal.size.Y / 2 + Config.HOLE_MARGIN,
						reach = math.sqrt(farX * farX + farY * farY),
						waveTime = math.max(
							Config.WAVE_TIME,
							math.sqrt(farX * farX + farY * farY) / Config.WAVE_SPEED
						),
						closed = nil,
						from = 1,
					}
					table.insert(panel.marks, made)
					mark = made
					pickTimer = math.huge
					if started then
						fire(portal.part, portal.cframe.Position)
					end
				end
				local kept = mark :: Mark
				-- A portal under a shuttle rides along with it.
				kept.hole.x, kept.hole.y = at.X, at.Y
				found[kept] = true
			end
		end

		table.clear(panel.holes)
		table.clear(panel.pulses)
		panel.busy = false
		for index = #panel.marks, 1, -1 do
			local mark = panel.marks[index]
			local age = now - mark.born
			if not found[mark] and not mark.closed then
				mark.closed = now
				mark.from = math.clamp(age / PortalView.OpenTime, 0, 1)
			end
			local closed = mark.closed
			local open = if closed
				then mark.from * (1 - (now - closed) / PortalView.CloseTime)
				else math.clamp(age / PortalView.OpenTime, 0, 1)
			if closed and open <= 0 then
				table.remove(panel.marks, index)
				panel.busy = true -- one more drawing, to make the sheet whole
				pickTimer = math.huge
				continue
			end
			local wide = smooth(math.max(open, 0))
			local hole = mark.hole
			hole.a, hole.b, hole.strength = mark.fullA * wide, mark.fullB * wide, wide
			table.insert(panel.holes, hole)
			if closed or age < math.max(PortalView.OpenTime, mark.waveTime * 1.3) then
				panel.busy = true
			end
			local run = age / mark.waveTime
			if not closed and run > 0 and run < 1.3 then
				table.insert(panel.pulses, {
					x = hole.x,
					y = hole.y,
					front = mark.reach * run,
					fade = math.clamp((1.3 - run) * 1.6, 0, 1) * (if calm then 0.4 else 1),
					slot = hole.slot,
				})
			end
		end
	end
	started = true
end

-- The panel aimed at while a portal is ready: livelier when one fits there, dimmed when none does.
local function findAim(camera: Camera)
	if aimed then
		aimed.goal = 0
		aimed = nil
	end
	local player = Players.LocalPlayer
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return
	end
	local state = portalState(root)
	local readyA, readyB = state:GetAttribute("PortalAReadyAt"), state:GetAttribute("PortalBReadyAt")
	if type(readyA) ~= "number" or type(readyB) ~= "number" or math.min(readyA, readyB) > time() then
		return
	end
	local characters: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(characters, other.Character)
		end
	end
	local origin, direction = Placement.aim(camera.CFrame, root, characters)
	if not direction then
		return
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = characters
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(origin, direction * Portals.PlaceRange, params)
	local panel = if hit then byPart[hit.Instance :: BasePart] else nil
	if not panel then
		return
	end
	-- Your own portals move out of the way of your next one.
	local others: { PortalMath.Portal } = {}
	for _, portal in PortalRegistry.getPlaced() do
		if portal.part:GetAttribute("OwnerId") ~= player.UserId then
			table.insert(others, portal)
		end
	end
	local fits = not panel.blocked
		and Placement.find(origin, direction, others, characters, Portals.RequireMarkedWalls) ~= nil
	panel.goal = if fits then 1 else -1
	aimed = panel
end

-- Gives the meshes of their own to the panel aimed at, the nearest ones and those with portals.
local function pickSlots(eye: Vector3)
	local detailed: { Panel } = {}
	for _, panel in panels do
		local s, y, distance = PortalPad.nearest(panel.pieces, eye)
		panel.distance = distance
		-- Never spend one on a sheet seen from behind the wall.
		local inFront = false
		for _, piece in panel.pieces do
			inFront = inFront or (eye - piece.frame.Position):Dot(piece.frame.ZVector) > -1
		end
		if panel.width > Config.FOCUS_LENGTH then
			local inset = Config.FOCUS_LENGTH / 2
			local x, z, nx, nz = PortalPad.at(panel.shape, math.clamp(s, inset, panel.width - inset))
			local out = Vector3.new(nx, 0, nz).Unit
			local up = Vector3.new(0, 1, 0)
			local point = Vector3.new(x, math.clamp(y, -panel.height / 4, panel.height / 4), z)
			panel.focusGoal = panel.frame * CFrame.fromMatrix(point, up:Cross(out), up, out)
		end
		if inFront and (panel.distance < Config.DETAIL_DISTANCE or #panel.marks > 0 or panel == aimed) then
			table.insert(detailed, panel)
		end
	end
	local function rank(panel: Panel): number
		return panel.distance
			- (if panel == aimed then 1000 else 0)
			- (if #panel.marks > 0 then 30 else 0)
			-- Keeps two panels at the same distance from trading places every time.
			- (if panel.slot then 4 else 0)
	end
	table.sort(detailed, function(a, b)
		return rank(a) < rank(b)
	end)

	local wanted: { [Panel]: boolean } = {} -- true: detailed
	local detailLeft = if low then 1 else Config.DETAIL_PANELS
	local occupiedLeft = Config.OCCUPIED_PANELS
	local order: { Panel } = {}
	for _, panel in detailed do
		if detailLeft > 0 and (panel.distance < Config.DETAIL_DISTANCE or panel == aimed) then
			detailLeft -= 1
			wanted[panel] = true
			table.insert(order, panel)
		elseif occupiedLeft > 0 and #panel.marks > 0 then
			occupiedLeft -= 1
			wanted[panel] = false
			table.insert(order, panel)
		end
	end
	for _, slot in slots do
		if slot.panel and wanted[slot.panel] ~= slot.detailed then
			release(slot)
		end
	end
	for _, panel in order do
		if panel.slot then
			continue
		end
		local isDetailed = wanted[panel]
		local free: Slot? = nil
		local spare: number? = nil
		local count = 0
		for index, slot in slots do
			if slot.detailed == isDetailed then
				count += 1
				if not slot.panel then
					if slot.size == panel.size then
						free = slot
						break
					end
					spare = index
				end
			end
		end
		if free then
			claim(free, panel)
		elseif not building and textures then
			local limit = if isDetailed then Config.DETAIL_PANELS else Config.OCCUPIED_PANELS
			if count >= limit and spare then
				destroySlot(table.remove(slots, spare) :: Slot)
				count -= 1
			end
			if count < limit then
				building = true
				task.spawn(function()
					local ok, made = pcall(newSlot, panel, isDetailed)
					building = false
					if ok then
						table.insert(slots, made)
						pickTimer = math.huge
					else
						warn(`A portal sheet got no mesh of its own: {made}`)
					end
				end)
			end
		end
	end
	for _, panel in panels do
		showFar(panel)
	end
end

-- Puts the few pink lights by the nearest sheets.
local function placeSpills()
	local near: { Panel } = {}
	for _, panel in panels do
		if panel.distance < Config.SPILL_DISTANCE and not panel.blocked then
			table.insert(near, panel)
		end
	end
	table.sort(near, function(a: Panel, b: Panel)
		return a.distance < b.distance
	end)
	for index, spill in spills do
		local panel = if low then nil else near[index]
		spill.panel = panel
		if panel then
			spill.home.CFrame = panel.focus * CFrame.new(Config.SPILL_OFFSET)
		end
		spill.light.Enabled = panel ~= nil
		spill.panel = panel
		local broad = panel ~= nil and Grid.scale(panel.height) > 1
		spill.light.Brightness = Config.SPILL_BRIGHTNESS * (if broad then Config.BROAD_SPILL else 1)
	end
end

local function readSettings()
	calm = GuiService.ReducedMotionEnabled
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	low = ok and level ~= Enum.SavedQualitySetting.Automatic and level.Value <= Config.LOW_QUALITY
end

-- Whether any of a panel can be on screen: inside a cone a little wider than the view.
local function onScreen(panel: Panel, camera: Camera): boolean
	local rel = panel.frame.Position - camera.CFrame.Position
	local look = camera.CFrame.LookVector
	local radius = math.sqrt(panel.width * panel.width + panel.height * panel.height) / 2
	local ahead = rel:Dot(look)
	if ahead < -radius then
		return false
	end
	local view = camera.ViewportSize
	local tangent = math.tan(math.rad(camera.FieldOfView) / 2)
		* math.sqrt(1 + (view.X / math.max(view.Y, 1)) ^ 2)
	return (rel - look * ahead).Magnitude <= math.max(ahead, 0) * tangent + radius * 1.5
end

local function nextSlot(turn: number, detailed: boolean): (Slot?, number)
	for offset = 1, #slots do
		local index = (turn + offset - 1) % #slots + 1
		local slot = slots[index]
		if slot.detailed == detailed and slot.panel and slot.panel.seen then
			return slot, index
		end
	end
	return nil, turn
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local speed = if calm then Config.CALM_SPEED else 1
	clock += dt * speed
	now += dt
	frameCount += 1
	pickTimer += dt
	aimTimer += dt

	gather()
	follow()
	findHoles()
	if aimTimer >= 1 / Config.AIM_RATE then
		aimTimer = 0
		local before = aimed
		findAim(camera)
		if aimed ~= before then
			pickTimer = math.huge
		end
	end
	-- How near the nearest sheet on screen is, and whether any shared one is on screen.
	local nearest, sharedSeen = math.huge, false
	for _, panel in panels do
		panel.seen = onScreen(panel, camera)
		if panel.seen then
			nearest = math.min(nearest, panel.distance)
			sharedSeen = sharedSeen or panel.slot == nil
		end
	end
	local blend = 1 - math.exp(-dt * Config.AIM_RESPONSE)
	for _, panel in panels do
		if panel.focus ~= panel.focusGoal then
			panel.focus = panel.focus:Lerp(panel.focusGoal, blend)
			if (panel.focus.Position - panel.focusGoal.Position).Magnitude < 0.05 then
				panel.focus = panel.focusGoal
			end
			if panel.slot then
				place(panel.slot, panel)
			end
			for _, spill in spills do
				if spill.panel == panel then
					spill.home.CFrame = panel.focus * CFrame.new(Config.SPILL_OFFSET)
				end
			end
		end
		if panel.aim ~= panel.goal then
			panel.aim += (panel.goal - panel.aim) * blend
			if math.abs(panel.aim - panel.goal) < 0.01 then
				panel.aim = panel.goal
			end
		end
		if panel.aim > 0 and not calm then
			panel.ahead += dt * Config.LIVE_SPEED * panel.aim
		end
	end

	if pickTimer >= 0.25 then
		pickTimer = 0
		readSettings()
		pickSlots(camera.CFrame.Position)
		placeSpills()
	end

	if plainOnly then
		plainTimer += dt
		if plainTimer >= 1 / Config.PLAIN_RATE then
			plainTimer = 0
			for _, panel in panels do
				if panel.plain and panel.distance < Config.PLAIN_DISTANCE then
					for _, look in panel.plain do
						look.move(clock + panel.ahead)
					end
				end
			end
		end
		return
	end

	local maps = textures
	-- Redrawn half as often when none is near, and not at all when none is on screen.
	local often = if nearest < Config.FULL_RATE_DISTANCE then 1 else 2
	if maps and nearest < math.huge and frameCount % (if low then 2 else often) == 0 then
		-- A quarter of one picture a frame; the aimed one takes turns with the calm one.
		local lively = aimed ~= nil and aimed.aim > 0
		local map = drawing or maps.calm
		local broad = map == maps.broad or map == maps.broadLive
		local ahead = if (map == maps.live or map == maps.broadLive) and aimed then aimed.ahead else 0
		drawing = map
		if map.step((clock + ahead) * (if broad then Config.BROAD_SPEED else 1)) then
			-- The next one in turn, of those a sheet on screen shows now.
			local wanted = { maps.calm }
			if lively and aimed then
				table.insert(wanted, if Grid.scale(aimed.height) > 1 then maps.broadLive else maps.live)
			end
			for _, panel in panels do
				if panel.seen and Grid.scale(panel.height) > 1 then
					table.insert(wanted, maps.broad)
					break
				end
			end
			drawingAt = drawingAt % #wanted + 1
			drawing = wanted[drawingAt]
		end
	end

	-- Where a portal is opening or closing, every frame.
	for _, slot in slots do
		if slot.panel and slot.panel.busy and slot.panel.seen then
			draw(slot, slot.panel)
		end
	end
	-- One other mesh a frame, in turn, so the cost does not grow with the number of panels: the near sheets every
	-- other frame, and between them a sheet with portals or one of the shared ones.
	if owed > 0 then
		owed -= 1
	elseif frameCount % 2 == 0 then
		if not low or frameCount % 4 == 0 then
			local slot, index = nextSlot(detailTurn, true)
			detailTurn = index
			if
				slot
				and slot.panel
				and not slot.panel.busy
				and (slot.panel.distance < Config.FULL_RATE_DISTANCE or frameCount % 4 == 0)
			then
				draw(slot, slot.panel)
				owed = #slot.grid.vertices // Config.POINTS_PER_TURN
			end
		end
	else
		local slot, index = nextSlot(occupiedTurn, false)
		if frameCount % 4 == 1 and slot and slot.panel then
			occupiedTurn = index
			if not slot.panel.busy then
				draw(slot, slot.panel)
				owed = #slot.grid.vertices // Config.POINTS_PER_TURN
			end
		elseif #sizeList > 0 and sharedSeen then
			farTurn = (farTurn + 1) % (#sizeList * Config.VARIANTS)
			local variants = sizeList[farTurn // Config.VARIANTS + 1]
			local variant = farTurn % Config.VARIANTS
			local grid = variants.grids[variant + 1]
			-- A large size has fewer variants than that.
			if grid then
				local relief = Config.RELIEF_FAR * (if calm then Config.CALM_RELIEF else 1)
				Grid.flow(grid, clock, relief, variant)
				owed = #grid.vertices // Config.POINTS_PER_TURN
			end
		end
	end
	build()
end

-- Starts every wall tagged for portals, now and later. Yields while the meshes' images are made.
function PortalSheets.start()
	folder = Instance.new("Folder")
	folder.Name = "PortalSheets"
	folder.Archivable = false
	folder.Parent = Workspace

	for index = 1, Config.SPILL_PANELS do
		local home = cosmetic("Spill", folder)
		home.Transparency = 1
		home.Size = Vector3.one * 0.2
		local light = Instance.new("PointLight")
		light.Color = Config.SPILL_COLOR
		light.Brightness = Config.SPILL_BRIGHTNESS
		light.Range = Config.SPILL_RANGE
		light.Shadows = false
		light.Enabled = false
		light.Parent = home
		spills[index] = { home = home, light = light, panel = nil }
	end

	local ok, problem = pcall(function()
		assert(not Config.FORCE_FALLBACK, "the plain look is forced in the config")
		-- Fails at once where the APIs are switched off, before any time is spent drawing.
		local try = AssetService:CreateEditableMesh()
		assert(try, "no memory left for a portal mesh")
		try:Destroy()
		textures = {
			calm = Liquid.new(),
			live = Liquid.new(),
			broad = Liquid.new(true),
			broadLive = Liquid.new(true),
		}
		for _, map in { textures.calm, textures.live, textures.broad, textures.broadLive } do
			repeat
				local whole = map.step(0)
				task.wait()
			until whole
		end
		finish = {
			roughness = solidImage(Config.ROUGHNESS),
			metalness = solidImage(Config.METALNESS),
		}
	end)
	if not ok then
		plainOnly = true
		textures = nil
		warn(`Portal sheets use the plain look: {problem}`)
	end

	CollectionService:GetInstanceAddedSignal(Portals.WallTag):Connect(addPanel)
	CollectionService:GetInstanceRemovedSignal(Portals.WallTag):Connect(removePart)
	for _, anchor in CollectionService:GetTagged(Portals.WallTag) do
		addPanel(anchor)
	end
	-- The undersides of the shuttles take portals too, when switched on.
	if PortalHosts.isEnabled() then
		PortalHosts.watch(addPanel)
	end
	RunService.PreRender:Connect(function(dt)
		debug.profilebegin("PortalSheets")
		local began = os.clock()
		step(dt)
		-- Read while measuring: milliseconds spent in this frame.
		folder:SetAttribute("Cost", (os.clock() - began) * 1000)
		debug.profileend()
	end)
end

return PortalSheets
