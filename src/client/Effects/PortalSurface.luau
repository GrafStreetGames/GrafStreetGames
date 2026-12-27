--!strict
-- The liquid sheet in every portal spot. Cosmetic only: no collision, no queries, no effect on shots.
--
-- One seamless mesh per sheet. A grid of vertices rides travelling waves (real relief with smooth normals), and the
-- same grid bends a single code-drawn texture through its UVs, so crest lines flow and fold without redrawing pixels.
-- Far panels all show a few shared meshes, so their cost does not grow with the number of panels. The nearest few
-- get their own detailed mesh, a raking light and the opening and closing sweep.
--
-- Needs "Allow Mesh / Image APIs" in a published game. Without it start() returns false and any baked still stays.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.PortalSurface)
local bake = require(script.Parent.PortalSurfaceBake)

export type State = "closed" | "opening" | "idle" | "near" | "closing"
type Phase = "closed" | "opening" | "open" | "closing"

type Grid = {
	mesh: EditableMesh,
	vertices: { number },
	normals: { number },
	uvs: { number },
	xs: { number },
	ys: { number },
	-- Reused every update, so animation creates no tables.
	positionValues: { Vector3 },
	normalValues: { Vector3 },
	uvValues: { Vector2 },
}

type Panel = {
	anchor: BasePart,
	-- Sheet space: right and up as seen from the front, Z out of the wall.
	frame: CFrame,
	variant: number,
	folder: Folder,
	far: MeshPart,
	back: MeshPart,
	backLook: SurfaceAppearance,
	spill: PointLight,
	spillHome: Attachment,
	phase: Phase,
	progress: number,
	-- Whether the current sweep began as an opening. Turning round mid-sweep keeps it, so nothing jumps.
	sweptOpen: boolean,
	near: number,
	distance: number,
	slot: Slot?,
}

type Slot = {
	grid: Grid,
	part: MeshPart,
	look: SurfaceAppearance,
	line: Grid,
	linePart: MeshPart,
	rake: Part,
	rakeLight: SpotLight,
	panel: Panel?,
}

type Sweep = { front: number, opening: boolean }

local WIDTH, HEIGHT = Config.SIZE.X, Config.SIZE.Y
local WAVES = Config.WAVES
local sin, cos = math.sin, math.cos

local PortalSurface = {}

local running = false
local clock = 0
local farTimer, pickTimer = math.huge, math.huge
local frameCount = 0
local textures: bake.Textures? = nil
local panels: { [BasePart]: Panel } = {}
local panelCount = 0
local slots: { Slot } = {}
local farGrids: { Grid } = {}
local backGrids: { Grid } = {}
local connections: { RBXScriptConnection } = {}

local function makeGrid(columns: number, rows: number): Grid
	-- Players' devices only have room for about 8 open-ended meshes, but over 70 fixed-size ones (measured in a
	-- Studio playtest). So the grid is laid out in one and kept as a fixed-size copy, which keeps the same IDs.
	local draft = AssetService:CreateEditableMesh()
	assert(draft, "no memory left for a portal mesh")
	local xs, ys, positions, faces = {}, {}, {}, {}
	for column = 0, columns do
		table.insert(xs, (column / columns - 0.5) * WIDTH)
	end
	for row = 0, rows do
		table.insert(ys, (0.5 - row / rows) * HEIGHT)
		for _, x in xs do
			table.insert(positions, Vector3.new(x, ys[row + 1], 0))
		end
	end
	local vertices = draft:BatchAdd(Enum.MeshAttribute.Vertex, positions) :: { number }
	for row = 0, rows - 1 do
		for column = 1, columns do
			local a = row * (columns + 1) + column
			local b = a + columns + 1
			table.insert(faces, { vertices[a], vertices[b], vertices[b + 1] })
			table.insert(faces, { vertices[a], vertices[b + 1], vertices[a + 1] })
		end
	end
	draft:BatchAdd(Enum.MeshAttribute.Face, faces)
	local mesh = AssetService:CreateEditableMeshAsync(Content.fromObject(draft), { FixedSize = true })
	draft:Destroy()
	local normals, uvs = {}, {}
	for index, vertex in vertices do
		normals[index] = mesh:GetVertexNormals(vertex)[1]
		uvs[index] = mesh:GetVertexUVs(vertex)[1]
	end
	return {
		mesh = mesh,
		vertices = vertices,
		normals = normals,
		uvs = uvs,
		xs = xs,
		ys = ys,
		positionValues = positions,
		normalValues = table.create(#vertices, Vector3.zAxis),
		uvValues = table.create(#vertices, Vector2.zero),
	}
end

local function makePart(content: Content, name: string): MeshPart
	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Config.DEEP
	return part
end

-- A flat mesh would give the part no depth and squash the relief, so it is measured with two corners pulled out.
local function makeGridPart(grid: Grid, name: string): MeshPart
	local mesh, first, last = grid.mesh, grid.vertices[1], grid.vertices[#grid.vertices]
	mesh:SetPosition(first, grid.positionValues[1] + Vector3.zAxis)
	mesh:SetPosition(last, grid.positionValues[#grid.vertices] - Vector3.zAxis)
	local part = makePart(Content.fromObject(mesh), name)
	mesh:SetPosition(first, grid.positionValues[1])
	mesh:SetPosition(last, grid.positionValues[#grid.vertices])
	return part
end

local function makeLook(color: Content, glow: Content): SurfaceAppearance
	local look = AssetService:CreateSurfaceAppearanceAsync({ ColorMap = color, EmissiveMask = glow })
	look.AlphaMode = Enum.AlphaMode.Transparency
	look.EmissiveStrength = Config.GLOW_IDLE
	return look
end

local function smooth(value: number): number
	local x = math.clamp(value, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Where the opening or closing wave front is at this height. It leans and ripples, never a straight wipe.
local function frontAt(front: number, y: number, t: number): number
	local reach = WIDTH / 2 + 2
	return -reach + 2 * reach * front + 0.9 * sin(0.55 * y + 3 * t) + 0.35 * sin(1.3 * y - 5 * t)
end

local waveCount = #WAVES
local columnSin: { { number } } = {}
local columnCos: { { number } } = {}
for index = 1, waveCount do
	columnSin[index], columnCos[index] = {}, {}
end
local rowSin, rowCos = table.create(waveCount, 0), table.create(waveCount, 0)

-- Moves a grid to time t. Sines are taken per row and per column and combined, not per vertex.
local function flow(grid: Grid, t: number, relief: number, variant: number, sweep: Sweep?)
	local xs, ys = grid.xs, grid.ys
	local positions, normals, uvs = grid.positionValues, grid.normalValues, grid.uvValues
	local span = Config.TEXTURE_SPAN
	local bend = Config.BEND
	local scroll = (Config.FLOW_SPEED * t) % 1 - variant * 0.37
	local lift = variant * 0.29
	local edgeLeft, edgeWidth = Config.EDGE_RELIEF, Config.EDGE_WIDTH

	for w, wave in WAVES do
		local sines, cosines = columnSin[w], columnCos[w]
		for i, x in xs do
			sines[i], cosines[i] = sin(wave.across * x), cos(wave.across * x)
		end
	end

	local index = 0
	for _, y in ys do
		local bendTurn = bend.up * y + bend.speed * t + variant
		local bendNow, bendSlope = bend.height * sin(bendTurn), bend.height * bend.up * cos(bendTurn)
		for w, wave in WAVES do
			local turn = wave.up * y - wave.speed * t + bendNow + variant * 2.1
			rowSin[w], rowCos[w] = sin(turn), cos(turn)
		end
		local v0 = 0.5 - y / span
		local rowShift = 0.03 * sin(5.1 * v0 + 0.7 * t)
		local rowEdge = math.min(1, (HEIGHT / 2 - math.abs(y)) / edgeWidth + edgeLeft)
		local front = if sweep then frontAt(sweep.front, y, t) else 0

		for i, x in xs do
			index += 1
			local height, slopeX, slopeY = 0, 0, 0
			for w, wave in WAVES do
				local sa, ca, sb, cb = columnSin[w][i], columnCos[w][i], rowSin[w], rowCos[w]
				-- Squaring sharpens crests and flattens troughs, like water.
				local swell = 0.5 + 0.5 * (sa * cb + ca * sb)
				height += wave.height * (2 * swell * swell - 0.75)
				local slope = wave.height * 2 * swell * (ca * cb - sa * sb)
				slopeX += slope * wave.across
				slopeY += slope * (wave.up + bendSlope)
			end
			local edge = relief * rowEdge * math.min(1, (WIDTH / 2 - math.abs(x)) / edgeWidth + edgeLeft)
			local z = height * edge
			slopeX *= edge
			slopeY *= edge

			local u0 = x / span + 0.5
			local u = u0 - scroll + rowShift + 0.018 * sin(9.3 * u0 + 4 * v0 - 0.9 * t) + 0.02 * height
			local v = v0 + lift + 0.034 * sin(4.7 * u0 - 0.8 * t) + 0.016 * sin(8.1 * v0 + 5 * u0 + 0.6 * t)

			local px = x
			if sweep then
				-- Columns past the front fold up onto it, so its edge is exact at any grid size.
				if sweep.opening then
					px = math.clamp(front, -WIDTH / 2, x)
				else
					px = math.clamp(front, x, WIDTH / 2)
				end
				u += (px - x) / span
				local away = (px - front) / Config.FRONT_WIDTH
				local rise = Config.FRONT_HEIGHT * math.exp(-away * away)
				z += rise
				slopeX -= rise * 2 * away / Config.FRONT_WIDTH
			end
			positions[index] = Vector3.new(px, y, z)
			normals[index] = Vector3.new(-slopeX, -slopeY, 1).Unit
			uvs[index] = Vector2.new(u, v)
		end
	end
	grid.mesh:BatchSetValues(grid.vertices, positions)
	grid.mesh:BatchSetValues(grid.normals, normals)
	grid.mesh:BatchSetValues(grid.uvs, uvs)
end

-- The layer behind stays flat and drifts slower and at another angle, which reads as depth when you move.
local function flowBack(grid: Grid, t: number, variant: number)
	local span = Config.BACK_SPAN
	local scroll = (Config.BACK_FLOW_SPEED * t) % 1
	local index = 0
	for _, y in grid.ys do
		for _, x in grid.xs do
			index += 1
			local u0, v0 = (0.94 * x - 0.34 * y) / span, (-0.94 * y - 0.34 * x) / span
			grid.uvValues[index] = Vector2.new(
				u0 - scroll + variant * 0.41 + 0.02 * sin(6 * v0 + 0.5 * t),
				v0 + variant * 0.23 + 0.025 * sin(5 * u0 - 0.6 * t)
			)
		end
	end
	grid.mesh:BatchSetValues(grid.uvs, grid.uvValues)
end

-- The thin bright line that runs along the front while a sheet opens or closes.
local function flowLine(grid: Grid, t: number, sweep: Sweep, width: number)
	local index = 0
	for _, y in grid.ys do
		local front = frontAt(sweep.front, y, t)
		local inside = math.abs(front) < WIDTH / 2 - width
		local columns = #grid.xs
		for column = 1, columns do
			index += 1
			local across = (column - 1) / (columns - 1) * 2 - 1
			-- Where the front is off the sheet, the line shrinks to nothing.
			local x = math.clamp(front, -WIDTH / 2, WIDTH / 2) + (if inside then across * width else 0)
			local bulge = if inside then width * (1 - across * across) else 0
			grid.positionValues[index] = Vector3.new(x, y, Config.FRONT_HEIGHT + bulge)
			grid.normalValues[index] = Vector3.new(across, 0, 1).Unit
		end
	end
	grid.mesh:BatchSetValues(grid.vertices, grid.positionValues)
	grid.mesh:BatchSetValues(grid.normals, grid.normalValues)
end

local function solidImage(color: Color3): Content
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(4, 4) })
	assert(image, "no memory left for the portal line")
	image:DrawRectangle(Vector2.zero, image.Size, color, 0, Enum.ImageCombineType.Overwrite)
	return Content.fromObject(image)
end

local function makeSlot(maps: bake.Textures, lineColor: Content, lineGlow: Content): Slot
	local grid = makeGrid(Config.NEAR_GRID.X, Config.NEAR_GRID.Y)
	local part = makeGridPart(grid, "Sheet")
	local look = makeLook(Content.fromObject(maps.color), Content.fromObject(maps.glow))
	look.Parent = part

	local line = makeGrid(2, Config.NEAR_GRID.Y)
	local linePart = makeGridPart(line, "Front")
	local lineLook = makeLook(lineColor, lineGlow)
	lineLook.AlphaMode = Enum.AlphaMode.Overlay
	lineLook.EmissiveStrength = Config.FRONT_GLOW
	lineLook.Parent = linePart

	local rake = Instance.new("Part")
	rake.Name = "Rake"
	rake.Anchored = true
	rake.CanCollide = false
	rake.CanQuery = false
	rake.CanTouch = false
	rake.CastShadow = false
	rake.Transparency = 1
	rake.Size = Vector3.one * 0.2
	local rakeLight = Instance.new("SpotLight")
	rakeLight.Face = Enum.NormalId.Front
	rakeLight.Color = Config.RAKE_COLOR
	rakeLight.Range = Config.RAKE_RANGE
	rakeLight.Angle = Config.RAKE_ANGLE
	rakeLight.Shadows = false
	rakeLight.Parent = rake
	return {
		grid = grid,
		part = part,
		look = look,
		line = line,
		linePart = linePart,
		rake = rake,
		rakeLight = rakeLight,
		panel = nil,
	}
end

local function sheetFrame(anchor: BasePart): CFrame
	return anchor.CFrame * CFrame.Angles(0, math.pi, 0)
end

local function release(slot: Slot)
	local panel = slot.panel
	if panel then
		panel.slot = nil
		slot.panel = nil
	end
	slot.part.Parent = nil
	slot.linePart.Parent = nil
	slot.rake.Parent = nil
end

local function claim(slot: Slot, panel: Panel)
	release(slot)
	slot.panel = panel
	panel.slot = slot
	slot.part.CFrame = panel.frame
	slot.linePart.CFrame = panel.frame
	slot.rake.CFrame = CFrame.lookAt(panel.frame:PointToWorldSpace(Config.RAKE_OFFSET), panel.frame.Position)
	slot.part.Parent = panel.folder
	slot.rake.Parent = panel.folder
end

local function addPanel(anchor: BasePart)
	local maps = textures
	if not maps or panels[anchor] then
		return
	end
	panelCount += 1
	local variant = (panelCount - 1) % Config.VARIANTS
	local frame = sheetFrame(anchor)
	local folder = Instance.new("Folder")
	folder.Name = "PortalSurface"

	local color, glow = Content.fromObject(maps.color), Content.fromObject(maps.glow)
	local far = makeGridPart(farGrids[variant + 1], "FarSheet")
	far.CFrame = frame
	makeLook(color, glow).Parent = far
	local back = makeGridPart(backGrids[variant + 1], "Depth")
	back.CFrame = frame * CFrame.new(0, 0, -Config.BACK_DEPTH)
	back.Parent = folder
	local backLook = makeLook(color, glow)
	backLook.AlphaMode = Enum.AlphaMode.Overlay
	backLook.Color = Config.BACK_TINT
	backLook.Parent = back

	local spillHome = Instance.new("Attachment")
	spillHome.Name = "Spill"
	spillHome.Parent = back
	local spill = Instance.new("PointLight")
	spill.Color = Config.SPILL_COLOR
	spill.Range = Config.SPILL_RANGE
	spill.Shadows = false
	spill.Parent = spillHome

	local closed = anchor:GetAttribute(Config.START_CLOSED) == true
	panels[anchor] = {
		anchor = anchor,
		frame = frame,
		variant = variant,
		folder = folder,
		far = far,
		back = back,
		backLook = backLook,
		spill = spill,
		spillHome = spillHome,
		phase = if closed then "closed" else "open",
		progress = if closed then 0 else 1,
		sweptOpen = closed,
		near = 0,
		distance = math.huge,
		slot = nil,
	}
	local still = anchor:FindFirstChild(Config.STILL)
	if still then
		still:Destroy()
	end
	folder.Parent = anchor
	pickTimer = math.huge
end

local function removePanel(anchor: BasePart)
	local panel = panels[anchor]
	if panel then
		if panel.slot then
			release(panel.slot)
		end
		panels[anchor] = nil
		panel.folder:Destroy()
		panel.far:Destroy()
	end
end

-- Gives the detailed meshes to sweeping panels first, then to the nearest open ones.
local function pickNearest(eye: Vector3)
	local wanted: { Panel } = {}
	local function rank(panel: Panel): number
		local sweeping = panel.phase == "opening" or panel.phase == "closing"
		return panel.distance - (if sweeping then Config.SWEEP_DISTANCE else 0)
	end
	for _, panel in panels do
		local toEye = eye - panel.frame.Position
		panel.distance = toEye.Magnitude
		local sweeping = panel.phase == "opening" or panel.phase == "closing"
		local limit = if sweeping then Config.SWEEP_DISTANCE else Config.NEAR_DISTANCE
		-- Never spend one on a sheet seen from behind the wall.
		local inFront = toEye:Dot(panel.frame.ZVector) > -1
		if panel.phase ~= "closed" and panel.distance < limit and inFront then
			table.insert(wanted, panel)
		end
	end
	table.sort(wanted, function(a, b)
		return rank(a) < rank(b)
	end)
	local keep: { [Panel]: boolean } = {}
	for index = 1, math.min(#wanted, #slots) do
		keep[wanted[index]] = true
	end
	for _, slot in slots do
		if slot.panel and not keep[slot.panel] then
			release(slot)
		end
	end
	for index = 1, math.min(#wanted, #slots) do
		local panel = wanted[index]
		if not panel.slot then
			for _, slot in slots do
				if not slot.panel then
					claim(slot, panel)
					break
				end
			end
		end
	end
end

local function advance(panel: Panel, dt: number, eye: Vector3)
	panel.distance = (eye - panel.frame.Position).Magnitude
	if panel.phase == "opening" then
		panel.progress += dt / Config.OPEN_TIME
		if panel.progress >= 1 then
			panel.progress, panel.phase = 1, "open"
		end
	elseif panel.phase == "closing" then
		panel.progress -= dt / Config.CLOSE_TIME
		if panel.progress <= 0 then
			panel.progress, panel.phase = 0, "closed"
			if panel.slot then
				release(panel.slot)
			end
		end
	end

	local nearGoal = smooth(1 - (panel.distance - Config.PLAYER_NEAR) / Config.PLAYER_FADE)
	panel.near += (nearGoal - panel.near) * (1 - math.exp(-dt * Config.NEAR_RESPONSE))

	local open = panel.progress
	panel.backLook.EmissiveStrength = Config.BACK_GLOW_CLOSED
		+ (Config.BACK_GLOW - Config.BACK_GLOW_CLOSED) * open
	-- The spill follows the biggest wave across the sheet, so its light rolls over the reveal and floor.
	local turn = clock * WAVES[1].speed + panel.variant * 2.1
	local spillAt = Config.SPILL_OFFSET + Vector3.new(Config.SPILL_DRIFT * sin(turn * 0.5), 0, 0)
	panel.spillHome.CFrame = CFrame.new(spillAt + Vector3.new(0, 0, Config.BACK_DEPTH))
	panel.spill.Brightness = Config.SPILL_BRIGHTNESS
		* open
		* (1 + 0.35 * panel.near)
		* (1 - Config.SPILL_PULSE * (0.5 + 0.5 * sin(turn)))
	panel.spill.Enabled = open > 0

	local showFar = panel.slot == nil and open >= 0.5
	panel.far.Parent = if showFar then panel.folder else nil
end

local function drawSlot(slot: Slot, panel: Panel)
	local fade = smooth(1 - (panel.distance - 20) / (Config.NEAR_DISTANCE - 20))
	local relief = Config.RELIEF_FAR + (Config.RELIEF_IDLE - Config.RELIEF_FAR) * fade
	relief += (Config.RELIEF_NEAR - Config.RELIEF_IDLE) * panel.near
	local sweep: Sweep? = nil
	if panel.phase ~= "open" then
		local front = if panel.sweptOpen then panel.progress else 1 - panel.progress
		sweep = { front = smooth(front), opening = panel.sweptOpen }
	end
	flow(slot.grid, clock, relief, panel.variant, sweep)
	if sweep then
		-- Thicker from far away, or it would break up into dots.
		flowLine(slot.line, clock, sweep, math.max(Config.FRONT_LINE, panel.distance * Config.FRONT_LINE_FAR))
	end
	slot.linePart.Parent = if sweep then panel.folder else nil
	slot.look.EmissiveStrength = Config.GLOW_IDLE + (Config.GLOW_NEAR - Config.GLOW_IDLE) * panel.near
	slot.rakeLight.Brightness = Config.RAKE_BRIGHTNESS * panel.progress * fade
end

-- Advances every sheet by dt, as seen from eye. start() calls this each frame unless it was told not to.
function PortalSurface.step(dt: number, eye: Vector3)
	if not textures then
		return
	end
	clock += dt
	frameCount += 1
	farTimer += dt
	pickTimer += dt
	for _, panel in panels do
		advance(panel, dt, eye)
	end
	if pickTimer >= 0.2 then
		pickTimer = 0
		pickNearest(eye)
		for _, panel in panels do
			panel.far.Parent = if panel.slot == nil and panel.progress >= 0.5 then panel.folder else nil
		end
	end
	if farTimer >= Config.FAR_RATE then
		farTimer = 0
		for variant = 0, Config.VARIANTS - 1 do
			flow(farGrids[variant + 1], clock, Config.RELIEF_FAR, variant, nil)
			flowBack(backGrids[variant + 1], clock, variant)
		end
	end
	for index, slot in slots do
		local panel = slot.panel
		if panel then
			-- Sheets you aren't standing at move every other frame.
			local everyFrame = panel.near > 0.5 or panel.phase ~= "open"
			if everyFrame or (frameCount + index) % 2 == 0 then
				drawSlot(slot, panel)
			end
		end
	end
end

local function build()
	local maps = bake()
	for variant = 0, Config.VARIANTS - 1 do
		farGrids[variant + 1] = makeGrid(Config.FAR_GRID.X, Config.FAR_GRID.Y)
		backGrids[variant + 1] = makeGrid(Config.BACK_GRID.X, Config.BACK_GRID.Y)
	end
	local lineColor, lineGlow = solidImage(Config.FRONT_COLOR), solidImage(Color3.new(1, 1, 1))
	for index = 1, Config.NEAR_PANELS do
		slots[index] = makeSlot(maps, lineColor, lineGlow)
	end
	textures = maps
end

-- Starts every part tagged Config.TAG, now and later. Yields while the texture is drawn.
-- manual: don't run each frame; the caller uses step(). For stills and edit mode.
function PortalSurface.start(manual: boolean?): boolean
	if running then
		return textures ~= nil
	end
	running = true
	local ok, problem = pcall(build)
	if not ok then
		warn(`Portal sheets are off: {problem}`)
		PortalSurface.stop()
		return false
	end
	if not running then
		-- stop() was called while the texture was being drawn.
		PortalSurface.stop()
		return false
	end
	for _, anchor in CollectionService:GetTagged(Config.TAG) do
		if anchor:IsA("BasePart") then
			addPanel(anchor)
		end
	end
	table.insert(
		connections,
		CollectionService:GetInstanceAddedSignal(Config.TAG):Connect(function(anchor)
			if anchor:IsA("BasePart") then
				addPanel(anchor)
			end
		end)
	)
	table.insert(
		connections,
		CollectionService:GetInstanceRemovedSignal(Config.TAG):Connect(function(anchor)
			if anchor:IsA("BasePart") then
				removePanel(anchor)
			end
		end)
	)
	if not manual then
		table.insert(
			connections,
			RunService.PreRender:Connect(function(dt)
				local camera = Workspace.CurrentCamera
				if camera then
					PortalSurface.step(dt, camera.CFrame.Position)
				end
			end)
		)
	end
	return true
end

function PortalSurface.stop()
	running = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for anchor in table.clone(panels) do
		removePanel(anchor)
	end
	for _, slot in slots do
		slot.part:Destroy()
		slot.linePart:Destroy()
		slot.rake:Destroy()
		slot.grid.mesh:Destroy()
		slot.line.mesh:Destroy()
	end
	table.clear(slots)
	for _, grids in { farGrids, backGrids } do
		for _, grid in grids do
			grid.mesh:Destroy()
		end
		table.clear(grids)
	end
	if textures then
		textures.color:Destroy()
		textures.glow:Destroy()
		textures = nil
	end
end

-- Both reverse cleanly if called mid-sweep, so a rolled back prediction can undo itself.
function PortalSurface.open(anchor: BasePart)
	local panel = panels[anchor]
	if panel and panel.phase ~= "open" and panel.phase ~= "opening" then
		if panel.phase == "closed" then
			panel.sweptOpen = true
		end
		panel.phase = "opening"
		pickTimer = math.huge
	end
end

function PortalSurface.close(anchor: BasePart)
	local panel = panels[anchor]
	if panel and panel.phase ~= "closed" and panel.phase ~= "closing" then
		if panel.phase == "open" then
			panel.sweptOpen = false
		end
		panel.phase = "closing"
		pickTimer = math.huge
	end
end

function PortalSurface.getState(anchor: BasePart): State?
	local panel = panels[anchor]
	if not panel then
		return nil
	end
	if panel.phase == "open" then
		return if panel.near > 0.5 then "near" else "idle"
	end
	return panel.phase
end

-- Freezes the current look into plain content that is saved with the place, so edit mode shows the sheet without
-- running code or uploading anything. Call after start(true) and step(). Studio only.
function PortalSurface.bakeStill(anchor: BasePart): boolean
	local panel, maps = panels[anchor], textures
	if not panel or not maps then
		return false
	end
	local function freeze(object: Object): Content
		local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(object))
		assert(result == Enum.CreateContentResult.Success, `could not freeze the still: {result}`)
		return content
	end
	local color, glow = freeze(maps.color), freeze(maps.glow)
	-- CreateSurfaceAppearanceAsync only takes live images. Setting frozen ones directly works in Studio.
	local function frozenLook(): SurfaceAppearance
		local look = Instance.new("SurfaceAppearance")
		look.ColorMapContent = color
		look.EmissiveMaskContent = glow
		look.AlphaMode = Enum.AlphaMode.Transparency
		look.EmissiveStrength = Config.GLOW_IDLE
		return look
	end
	local still = Instance.new("Folder")
	still.Name = Config.STILL
	local source = panel.slot
	local mesh = if source then source.grid.mesh else farGrids[panel.variant + 1].mesh
	local sheet = makePart(freeze(mesh), "Sheet")
	-- The frozen part is centred on the relief, not on the sheet's plane.
	sheet.CFrame = panel.frame * CFrame.new(mesh:GetCenter())
	frozenLook().Parent = sheet
	sheet.Parent = still
	local back = makePart(freeze(backGrids[panel.variant + 1].mesh), "Depth")
	back.CFrame = panel.back.CFrame
	local backLook = frozenLook()
	backLook.AlphaMode = Enum.AlphaMode.Overlay
	backLook.Color = Config.BACK_TINT
	backLook.EmissiveStrength = Config.BACK_GLOW
	backLook.Parent = back
	panel.spillHome:Clone().Parent = back
	back.Parent = still
	if source then
		source.rake:Clone().Parent = still
	end
	still.Parent = anchor
	return true
end

return PortalSurface
