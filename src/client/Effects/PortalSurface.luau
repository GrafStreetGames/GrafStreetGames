--!strict
--!optimize 2
-- The liquid sheet in every portal spot. Cosmetic only: no collision, no queries, no effect on shots.
--
-- One seamless mesh per sheet. A grid of vertices rides travelling waves (real relief with smooth normals), and the
-- same grid bends code-drawn textures through its UVs, so crest lines flow and fold without redrawing pixels.
-- The sheet itself is solid: see-through pixels next to solid ones tear into hard-edged holes. Depth comes from a second
-- copy of the mesh just in front that only carries fine veins, and from a dark layer behind that a closed spot shows.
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
	colors: { number },
	xs: { number },
	ys: { number },
	-- Reused every update, so animation creates no tables.
	positionValues: { Vector3 },
	normalValues: { Vector3 },
	uvValues: { Vector2 },
	colorValues: { Color3 },
	updates: number,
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
	edges: { Part },
	phase: Phase,
	progress: number,
	-- Whether the current sweep began as an opening. Turning round mid-sweep keeps it, so nothing jumps.
	sweptOpen: boolean,
	near: number,
	-- 1 while a sweep runs, easing back to 0 after it.
	settle: number,
	distance: number,
	slot: Slot?,
}

type Slot = {
	grid: Grid,
	part: MeshPart,
	look: SurfaceAppearance,
	veil: MeshPart,
	line: Grid,
	linePart: MeshPart,
	rake: Part,
	rakeLight: SpotLight,
	panel: Panel?,
}

type Sweep = { front: number, opening: boolean }

-- The opening, and the sheet that laps under its lip.
local OPEN_WIDTH, OPEN_HEIGHT = Config.SIZE.X, Config.SIZE.Y
local WIDTH, HEIGHT = OPEN_WIDTH + 2 * Config.LAP, OPEN_HEIGHT + 2 * Config.LAP
local WAVES = Config.WAVES
-- The floating veins stop just inside the light line instead of crossing it.
local VEIL_TRIM = 2 * Config.EDGE_LINE
local VEIL_SCALE = Vector3.new((OPEN_WIDTH - VEIL_TRIM) / WIDTH, (OPEN_HEIGHT - VEIL_TRIM) / HEIGHT, 1)
local BACK_SCALE = Vector3.new(1 + 2 * Config.BACK_LAP / WIDTH, 1 + 2 * Config.BACK_LAP / HEIGHT, 1)
local sin, cos = math.sin, math.cos

-- Ready-made shades from trough to crest, so shading creates no colours while running.
local SHADES = 64
local shades: { Color3 } = {}
for index = 0, SHADES do
	shades[index + 1] = Config.SHADE_TROUGH:Lerp(Config.SHADE_CREST, index / SHADES)
end

local PortalSurface = {}

local running = false
local clock = 0
local farTimer, pickTimer = math.huge, math.huge
local frameCount = 0
local farNext = 0
local textures: bake.Textures? = nil
-- Single-colour images for roughness and metalness.
local finish: { roughness: EditableImage, metalness: EditableImage }? = nil
local frontImages: { EditableImage } = {}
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
	local normals, uvs, colors = {}, {}, {}
	for index, vertex in vertices do
		normals[index] = mesh:GetVertexNormals(vertex)[1]
		uvs[index] = mesh:GetVertexUVs(vertex)[1]
		colors[index] = mesh:GetVertexColors(vertex)[1]
	end
	return {
		mesh = mesh,
		vertices = vertices,
		normals = normals,
		uvs = uvs,
		colors = colors,
		xs = xs,
		ys = ys,
		positionValues = positions,
		normalValues = table.create(#vertices, Vector3.zAxis),
		uvValues = table.create(#vertices, Vector2.zero),
		colorValues = table.create(#vertices, Config.SHADE_CREST),
		updates = 0,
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

local function solidImage(color: Color3): EditableImage
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(4, 4) })
	assert(image, "no memory left for a portal image")
	image:DrawRectangle(Vector2.zero, image.Size, color, 0, Enum.ImageCombineType.Overwrite)
	return image
end

local function makeSheetLook(maps: bake.Textures): SurfaceAppearance
	local surface = assert(finish, "the finish is made first")
	local look = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = Content.fromObject(maps.body),
		EmissiveMask = Content.fromObject(maps.glow),
		RoughnessMap = Content.fromObject(surface.roughness),
		MetalnessMap = Content.fromObject(surface.metalness),
	})
	look.AlphaMode = Enum.AlphaMode.Overlay
	look.EmissiveTint = Config.EMISSIVE
	look.EmissiveStrength = Config.GLOW_IDLE
	return look
end

-- For soft see-through layers. Their part needs a little transparency, or the engine cuts edges hard.
local SOFT = 0.02
local function makeSoftLook(color: EditableImage, glow: EditableImage, strength: number): SurfaceAppearance
	local look = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = Content.fromObject(color),
		EmissiveMask = Content.fromObject(glow),
	})
	look.AlphaMode = Enum.AlphaMode.Transparency
	look.EmissiveStrength = strength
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
local shadeTotal = 0
for index = 1, waveCount do
	shadeTotal += Config.SHADE_WAVES[index]
end
-- How far out the sheet's edge stands in each row of the last sweeping grid, for the glow that rides on it.
local frontTops: { number } = {}
local rowSin, rowCos = table.create(waveCount, 0), table.create(waveCount, 0)

-- Moves a grid to time t. Sines are taken per row and per column and combined, not per vertex.
local function flow(grid: Grid, t: number, relief: number, variant: number, sweep: Sweep?)
	local colors, shadeWaves = grid.colorValues, Config.SHADE_WAVES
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
	for row, y in ys do
		local bendTurn = bend.up * y + bend.speed * t + variant
		local bendNow, bendSlope = bend.height * sin(bendTurn), bend.height * bend.up * cos(bendTurn)
		for w, wave in WAVES do
			local turn = wave.up * y - wave.speed * t + bendNow + variant * 2.1
			rowSin[w], rowCos[w] = sin(turn), cos(turn)
		end
		local v0 = 0.5 - y / span
		local rowShift = 0.03 * sin(5.1 * v0 + 0.7 * t)
		-- Flat under the lip, rising from the opening's edge inwards.
		local rowEdge = math.min(1, math.max(0, OPEN_HEIGHT / 2 - math.abs(y)) / edgeWidth + edgeLeft)
		local front = if sweep then frontAt(sweep.front, y, t) else 0
		local top = 0

		for i, x in xs do
			index += 1
			local height, slopeX, slopeY, shade = 0, 0, 0, 0
			for w, wave in WAVES do
				local sa, ca, sb, cb = columnSin[w][i], columnCos[w][i], rowSin[w], rowCos[w]
				-- Squaring sharpens crests and flattens troughs, like water.
				local swell = 0.5 + 0.5 * (sa * cb + ca * sb)
				shade += shadeWaves[w] * swell
				height += wave.height * (2 * swell * swell - 0.75)
				local slope = wave.height * 2 * swell * (ca * cb - sa * sb)
				slopeX += slope * wave.across
				slopeY += slope * (wave.up + bendSlope)
			end
			local px = x
			if sweep then
				-- Columns past the front fold up onto it, so its edge is exact at any grid size.
				if sweep.opening then
					px = math.clamp(front, -WIDTH / 2, x)
				else
					px = math.clamp(front, x, WIDTH / 2)
				end
			end
			local edge = relief
				* rowEdge
				* math.min(1, math.max(0, OPEN_WIDTH / 2 - math.abs(px)) / edgeWidth + edgeLeft)
			local z = height * edge
			slopeX *= edge
			slopeY *= edge

			local u0 = x / span + 0.5
			local u = u0 - scroll + rowShift + 0.018 * sin(9.3 * u0 + 4 * v0 - 0.9 * t) + 0.03 * height
			local v = v0 + lift + 0.034 * sin(4.7 * u0 - 0.8 * t) + 0.016 * sin(8.1 * v0 + 5 * u0 + 0.6 * t)

			if sweep then
				u += (px - x) / span
				local away = (px - front) / Config.FRONT_WIDTH
				local crest = math.exp(-away * away)
				local rise = Config.FRONT_HEIGHT * crest * edge / relief
				shade += (shadeTotal - shade) * crest
				z += rise
				if px == front then
					top = math.max(top, z)
				end
				slopeX -= rise * 2 * away / Config.FRONT_WIDTH
			end
			positions[index] = Vector3.new(px, y, z)
			normals[index] = Vector3.new(-slopeX, -slopeY, 1).Unit
			uvs[index] = Vector2.new(u, v)
			shade = math.clamp(shade / shadeTotal, 0, 1)
			colors[index] = shades[(shade * shade * (3 - 2 * shade) * SHADES + 0.5) // 1 + 1]
		end
		if sweep then
			frontTops[row] = top
		end
	end
	grid.mesh:BatchSetValues(grid.vertices, positions)
	grid.mesh:BatchSetValues(grid.normals, normals)
	grid.mesh:BatchSetValues(grid.uvs, uvs)
	-- Shades change slowly, so they are sent every other time.
	grid.updates += 1
	if sweep or grid.updates % 2 == 1 then
		grid.mesh:BatchSetValues(grid.colors, colors)
	end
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

-- The glow that runs along the front while a sheet opens or closes. Call right after flow(), with the same rows. The image holds the glow's profile across and its
-- strength down, so each row picks how bright it is: uneven along its height, and gone before it reaches the frame.
local function flowLine(grid: Grid, t: number, sweep: Sweep, scale: number)
	local index = 0
	local columns = #grid.xs
	for row, y in grid.ys do
		local front = frontAt(sweep.front, y, t)
		local uneven = 0.62 + 0.26 * sin(0.7 * y + 2.2 * t) + 0.12 * sin(1.9 * y - 3.1 * t)
		local room = smooth((OPEN_WIDTH / 2 - math.abs(front)) / 1.6)
			* smooth((OPEN_HEIGHT / 2 - math.abs(y)) / 1.4)
		local width = Config.FRONT_GLOW_WIDTH * scale * (0.45 + 0.55 * uneven)
		local x = math.clamp(front, -OPEN_WIDTH / 2, OPEN_WIDTH / 2)
		for column = 1, columns do
			index += 1
			local across = (column - 1) / (columns - 1) * 2 - 1
			local reach = math.clamp(x + across * width, -OPEN_WIDTH / 2, OPEN_WIDTH / 2)
			grid.positionValues[index] = Vector3.new(reach, y, frontTops[row] + Config.FRONT_LIFT)
			grid.uvValues[index] = Vector2.new(across * 0.48 + 0.5, 0.98 - 0.96 * uneven * room)
		end
	end
	grid.mesh:BatchSetValues(grid.vertices, grid.positionValues)
	grid.mesh:BatchSetValues(grid.uvs, grid.uvValues)
end

local function drawFrontImage(): EditableImage
	local size = Vector2.new(128, 32)
	local pixels = buffer.create(size.X * size.Y * 4)
	for y = 0, size.Y - 1 do
		local strength = 1 - y / (size.Y - 1)
		for x = 0, size.X - 1 do
			local away = math.abs((x + 0.5) / size.X * 2 - 1)
			local core = math.exp(-(away / Config.FRONT_CORE) ^ 2) * strength
			local halo = 0.9 * math.exp(-away * 4.5) * (1 - away) * strength
			local color = Config.FRONT_COLOR:Lerp(Config.FRONT_HOT, core)
			local at = (y * size.X + x) * 4
			buffer.writeu8(pixels, at, color.R * 255)
			buffer.writeu8(pixels, at + 1, color.G * 255)
			buffer.writeu8(pixels, at + 2, color.B * 255)
			buffer.writeu8(pixels, at + 3, math.min(1, core + halo) * 255)
		end
	end
	local image = AssetService:CreateEditableImage({ Size = size })
	assert(image, "no memory left for the portal front")
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	return image
end

local function makeSlot(maps: bake.Textures, front: EditableImage, white: EditableImage): Slot
	local grid = makeGrid(Config.NEAR_GRID.X, Config.NEAR_GRID.Y)
	local part = makeGridPart(grid, "Sheet")
	local look = makeSheetLook(maps)
	look.Parent = part
	local veil = makeGridPart(grid, "Veil")
	veil.Size *= VEIL_SCALE
	makeSoftLook(maps.veil, white, Config.VEIL_GLOW).Parent = veil

	local line = makeGrid(8, Config.NEAR_GRID.Y)
	local linePart = makeGridPart(line, "Front")
	linePart.Transparency = SOFT
	makeSoftLook(front, white, Config.FRONT_GLOW).Parent = linePart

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
		veil = veil,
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
	slot.veil.Parent = nil
	slot.linePart.Parent = nil
	slot.rake.Parent = nil
end

local function claim(slot: Slot, panel: Panel)
	release(slot)
	slot.panel = panel
	panel.slot = slot
	slot.part.CFrame = panel.frame
	slot.veil.CFrame = panel.frame * CFrame.new(0, 0, Config.VEIL_GAP)
	slot.linePart.CFrame = panel.frame
	slot.rake.CFrame = CFrame.lookAt(panel.frame:PointToWorldSpace(Config.RAKE_OFFSET), panel.frame.Position)
	slot.part.Parent = panel.folder
	slot.rake.Parent = panel.folder
end

local function makeEdges(frame: CFrame, parent: Instance): { Part }
	local thick = Config.EDGE_LINE
	local edges = {}
	for _, side in { -1, 1 } do
		local across = Vector3.new(0, side * (OPEN_HEIGHT - thick) / 2, Config.EDGE_LINE_OFFSET)
		local up = Vector3.new(side * (OPEN_WIDTH - thick) / 2, 0, Config.EDGE_LINE_OFFSET)
		for _, bar in
			{
				{ at = across, size = Vector3.new(OPEN_WIDTH, thick, thick) },
				{ at = up, size = Vector3.new(thick, OPEN_HEIGHT - thick * 2, thick) },
			}
		do
			local part = Instance.new("Part")
			part.Name = "Edge"
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Material = Enum.Material.Neon
			part.Size = bar.size
			part.CFrame = frame * CFrame.new(bar.at)
			part.Parent = parent
			table.insert(edges, part)
		end
	end
	return edges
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

	local far = makeGridPart(farGrids[variant + 1], "FarSheet")
	far.CFrame = frame
	makeSheetLook(maps).Parent = far
	local back = makeGridPart(backGrids[variant + 1], "Depth")
	back.CFrame = frame * CFrame.new(0, 0, -Config.BACK_DEPTH)
	back.Size *= BACK_SCALE
	back.Parent = folder
	local backLook = makeSheetLook(maps)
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
		edges = makeEdges(frame, folder),
		phase = if closed then "closed" else "open",
		progress = if closed then 0 else 1,
		sweptOpen = closed,
		near = 0,
		settle = 0,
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

	if panel.phase == "opening" or panel.phase == "closing" then
		panel.settle = math.min(1, panel.settle + dt / 0.2)
	else
		panel.settle = math.max(0, panel.settle - dt / Config.SETTLE_TIME)
	end
	local settle = smooth(panel.settle)

	local open = panel.progress
	panel.backLook.EmissiveStrength = Config.BACK_GLOW * (1 + settle)
	local edge = Config.EDGE_CLOSED:Lerp(Config.EDGE_OPEN, math.min(1, open + 0.3 * settle))
	for _, part in panel.edges do
		part.Color = edge
	end
	-- The spill follows the biggest wave across the sheet, so its light rolls over the reveal and floor.
	local turn = clock * WAVES[1].speed + panel.variant * 2.1
	local spillAt = Config.SPILL_OFFSET + Vector3.new(Config.SPILL_DRIFT * sin(turn * 0.5), 0, 0)
	panel.spillHome.CFrame = CFrame.new(spillAt + Vector3.new(0, 0, Config.BACK_DEPTH))
	local rolling = (1 + 0.35 * panel.near) * (1 - Config.SPILL_PULSE * (0.5 + 0.5 * sin(turn)))
	panel.spill.Brightness = Config.SPILL_CLOSED
		+ (Config.SPILL_BRIGHTNESS * rolling - Config.SPILL_CLOSED) * open
		+ Config.SETTLE_SPILL * settle

	local showFar = panel.slot == nil and open >= 0.5
	panel.far.Parent = if showFar then panel.folder else nil
end

local function drawSlot(slot: Slot, panel: Panel)
	local fade = smooth(1 - (panel.distance - 20) / (Config.NEAR_DISTANCE - 20))
	local relief = Config.RELIEF_FAR + (Config.RELIEF_IDLE - Config.RELIEF_FAR) * fade
	relief += (Config.RELIEF_NEAR - Config.RELIEF_IDLE) * panel.near + Config.SETTLE_RELIEF * smooth(
		panel.settle
	)
	local sweep: Sweep? = nil
	if panel.phase ~= "open" then
		local front = if panel.sweptOpen then panel.progress else 1 - panel.progress
		sweep = { front = smooth(front), opening = panel.sweptOpen }
	end
	flow(slot.grid, clock, relief, panel.variant, sweep)
	if sweep then
		flowLine(slot.line, clock, sweep, math.max(1, panel.distance / Config.FRONT_FAR))
	end
	slot.linePart.Parent = if sweep then panel.folder else nil
	slot.look.EmissiveStrength = Config.GLOW_IDLE
		+ (Config.GLOW_NEAR - Config.GLOW_IDLE) * panel.near
		+ Config.SETTLE_GLOW * smooth(panel.settle)
	local faded = smooth((panel.distance - Config.VEIL_FADE.X) / (Config.VEIL_FADE.Y - Config.VEIL_FADE.X))
	slot.veil.Transparency = SOFT + (1 - SOFT) * faded
	slot.veil.Parent = if faded < 1 then panel.folder else nil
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
	-- One shared mesh at a time, so the work is spread over frames.
	if farTimer >= Config.FAR_RATE / Config.VARIANTS then
		farTimer = 0
		farNext = (farNext + 1) % Config.VARIANTS
		flow(farGrids[farNext + 1], clock, Config.RELIEF_FAR, farNext, nil)
		flowBack(backGrids[farNext + 1], clock, farNext)
	end
	for index, slot in slots do
		local panel = slot.panel
		if panel then
			-- Sheets you aren't standing at move every other frame.
			local everyFrame = panel.near > 0.75 or panel.phase ~= "open"
			if everyFrame or (frameCount + index) % 2 == 0 then
				drawSlot(slot, panel)
			end
		end
	end
end

local function build()
	local maps = bake()
	textures = maps
	local function grey(level: number): EditableImage
		return solidImage(Color3.new(level, level, level))
	end
	finish = { roughness = grey(Config.ROUGHNESS), metalness = grey(Config.METALNESS) }
	for variant = 0, Config.VARIANTS - 1 do
		farGrids[variant + 1] = makeGrid(Config.FAR_GRID.X, Config.FAR_GRID.Y)
		backGrids[variant + 1] = makeGrid(Config.BACK_GRID.X, Config.BACK_GRID.Y)
	end
	frontImages = { drawFrontImage(), grey(1) }
	for index = 1, Config.NEAR_PANELS do
		slots[index] = makeSlot(maps, frontImages[1], frontImages[2])
	end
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
		slot.veil:Destroy()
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
		textures.body:Destroy()
		textures.glow:Destroy()
		textures.veil:Destroy()
		textures = nil
	end
	if finish then
		finish.roughness:Destroy()
		finish.metalness:Destroy()
		finish = nil
	end
	for _, image in frontImages do
		image:Destroy()
	end
	table.clear(frontImages)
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
	local panel, maps, surface = panels[anchor], textures, finish
	if not panel or not maps or not surface then
		return false
	end
	local function freeze(object: Object): Content
		local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(object))
		assert(result == Enum.CreateContentResult.Success, `could not freeze the still: {result}`)
		return content
	end
	local body, glow, veil = freeze(maps.body), freeze(maps.glow), freeze(maps.veil)
	local roughness, metalness = freeze(surface.roughness), freeze(surface.metalness)
	-- CreateSurfaceAppearanceAsync only takes live images. Setting frozen ones directly works in Studio.
	local function frozenLook(strength: number): SurfaceAppearance
		local look = Instance.new("SurfaceAppearance")
		look.ColorMapContent = body
		look.EmissiveMaskContent = glow
		look.RoughnessMapContent = roughness
		look.MetalnessMapContent = metalness
		look.AlphaMode = Enum.AlphaMode.Overlay
		look.EmissiveTint = Config.EMISSIVE
		look.EmissiveStrength = strength
		return look
	end
	local still = Instance.new("Folder")
	still.Name = Config.STILL
	local source = panel.slot
	local mesh = if source then source.grid.mesh else farGrids[panel.variant + 1].mesh
	local frozenMesh = freeze(mesh)
	-- The frozen part is centred on the relief, not on the sheet's plane.
	local middle = CFrame.new(mesh:GetCenter())
	local sheet = makePart(frozenMesh, "Sheet")
	sheet.CFrame = panel.frame * middle
	frozenLook(Config.GLOW_IDLE).Parent = sheet
	sheet.Parent = still
	if source then
		local veilPart = makePart(frozenMesh, "Veil")
		veilPart.CFrame = panel.frame * CFrame.new(0, 0, Config.VEIL_GAP) * middle
		veilPart.Transparency = SOFT
		veilPart.Size *= VEIL_SCALE
		local veilLook = Instance.new("SurfaceAppearance")
		veilLook.ColorMapContent = veil
		veilLook.EmissiveMaskContent = freeze(frontImages[2])
		veilLook.AlphaMode = Enum.AlphaMode.Transparency
		veilLook.EmissiveStrength = Config.VEIL_GLOW
		veilLook.Parent = veilPart
		veilPart.Parent = still
		source.rake:Clone().Parent = still
	end
	local back = makePart(freeze(backGrids[panel.variant + 1].mesh), "Depth")
	back.CFrame = panel.back.CFrame
	back.Size *= BACK_SCALE
	local backLook = frozenLook(Config.BACK_GLOW)
	backLook.Color = Config.BACK_TINT
	backLook.Parent = back
	panel.spillHome:Clone().Parent = back
	back.Parent = still
	for _, edge in panel.edges do
		edge:Clone().Parent = still
	end
	still.Parent = anchor
	return true
end

return PortalSurface
