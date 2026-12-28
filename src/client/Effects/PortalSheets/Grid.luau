--!strict
--!native
--!optimize 2
-- A pad may be bent: the sheet is worked out flat, by distance along the pad and height, and then laid round its
-- pieces, so the waves run straight over the joints.
--
-- One liquid sheet as a mesh of a fixed size in studs: a grid of vertices riding travelling waves, with the same grid
-- bending the textures through its UVs. A portal opens in it: the liquid parts to the oval, its waves bend round the
-- rim, and a second mesh of the same points, coloured and see-through, takes on the portal's colour there.

local AssetService = game:GetService("AssetService")

local Shared = game:GetService("ReplicatedStorage").Shared.Config
local Config = require(Shared.PortalSurface)
local PortalPad = require(game:GetService("ReplicatedStorage").Shared.PortalPad)
local PortalView = require(Shared.PortalView)

-- A placed portal in sheet space: its middle and half size now (smaller while it opens or closes), which end it is
-- and how much of it there is, 0 to 1.
export type Hole = { x: number, y: number, a: number, b: number, slot: number, strength: number }
-- The wave that runs over the sheet from where a shot landed: how far it has got and how much is left of it.
export type Pulse = { x: number, y: number, front: number, fade: number, slot: number }

-- The see-through copy of a sheet that carries the portals' colours.
export type Tint = {
	mesh: EditableMesh,
	part: MeshPart,
	points: { number },
	ids: { number },
	positions: { Vector3 },
	colors: { Color3 },
	alphas: { number },
}

export type Grid = {
	mesh: EditableMesh,
	width: number,
	height: number,
	-- The wall part's own size, without the lap.
	openWidth: number,
	openHeight: number,
	vertices: { number },
	normals: { number },
	uvs: { number },
	colors: { number },
	xs: { number },
	ys: { number },
	shape: PortalPad.Shape,
	bent: boolean,
	-- How many times larger than on a normal pad the pattern is: Grid.scale.
	scale: number,
	-- For each column of a bent sheet: PortalPad.at.
	bends: { { number } },
	-- Reused every update, so animation creates no tables.
	positionValues: { Vector3 },
	normalValues: { Vector3 },
	uvValues: { Vector2 },
	colorValues: { Color3 },
	updates: number,
	tint: Tint?,
}

local sin, cos, sqrt, atan2 = math.sin, math.cos, math.sqrt, math.atan2
local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local WAVES = Config.WAVES

-- Ready-made shades from trough to crest, so shading creates no colours while running.
local SHADES = 64
local shades: { Color3 } = {}
for index = 0, SHADES do
	shades[index + 1] = Config.SHADE_TROUGH:Lerp(Config.SHADE_CREST, index / SHADES)
end

local shadeTotal = 0
for index = 1, #WAVES do
	shadeTotal += Config.SHADE_WAVES[index]
end

-- Ready-made colours of the tint: from slot A to slot B, each from its body colour to its pale one.
local MIXES, HOTS = 8, 8
local tints: { Color3 } = {}
for mix = 0, MIXES do
	for hot = 0, HOTS do
		-- Darker than the outline: the sheet takes the colour on, it does not glare.
		local function tone(look: typeof(PortalView.EndA)): Color3
			local low, high = look.Deep:Lerp(look.Body, 0.25), look.Body:Lerp(look.Hot, 0.5)
			return low:Lerp(high, hot / HOTS)
		end
		local a, b = tone(PortalView.EndA), tone(PortalView.EndB)
		tints[mix * (HOTS + 1) + hot + 1] = a:Lerp(b, mix / MIXES)
	end
end

local columnSin: { { number } } = {}
local columnCos: { { number } } = {}
for index = 1, #WAVES do
	columnSin[index], columnCos[index] = {}, {}
end
local rowSin, rowCos = table.create(#WAVES, 0), table.create(#WAVES, 0)

-- The same for a broad pad: by how much of the full colour a point has, then by shade.
local LIFTS = 8
local broadShades: { Color3 } = {}
for lift = 0, LIFTS do
	for index = 0, SHADES do
		local middle = Config.BROAD_TROUGH:Lerp(Config.SHADE_CREST, index / SHADES)
		local dim = Config.BROAD_MIDDLE
		local low = Color3.new(middle.R * dim.R, middle.G * dim.G, middle.B * dim.B)
		broadShades[lift * (SHADES + 1) + index + 1] = low:Lerp(middle, lift / LIFTS)
	end
end

local Grid = {}

-- How many times larger the pattern is on a pad of this height. 1 on a normal pad.
function Grid.scale(height: number): number
	if height <= Config.NORMAL_HEIGHT then
		return 1
	end
	local over = (height - Config.NORMAL_HEIGHT) / Config.NORMAL_HEIGHT
	return math.min(1 + over * Config.BROAD_GROWTH, Config.BROAD_MOST)
end

-- Yields.
function Grid.new(shape: PortalPad.Shape, cell: number, points: number): Grid
	local openWidth, openHeight = shape.width, shape.height
	cell = math.max(cell, math.sqrt(openWidth * openHeight / points))
	local rows = math.max(1, math.round(openHeight / cell))
	local bent = #shape.segments > 1
	local width, height = openWidth + 2 * Config.LAP, openHeight + 2 * Config.LAP
	-- Players' devices only have room for about 8 open-ended meshes, but over 70 fixed-size ones (measured in a
	-- Studio playtest). So the grid is laid out in one and kept as a fixed-size copy, which keeps the same IDs.
	local draft = AssetService:CreateEditableMesh()
	assert(draft, "no memory left for a portal mesh")
	local xs, ys, positions, faces = {}, {}, {}, {}
	-- A column lies on every joint.
	table.insert(xs, -width / 2)
	for _, segment in shape.segments do
		local count = math.max(1, math.round(segment.width / cell))
		for column = 1, count do
			table.insert(xs, segment.s + segment.width * column / count - openWidth / 2)
		end
	end
	local columns = #xs - 1
	local bends = {}
	for index, x in xs do
		bends[index] = { PortalPad.at(shape, x + openWidth / 2) }
	end
	for row = 0, rows do
		table.insert(ys, (0.5 - row / rows) * height)
		for index, x in xs do
			local y = ys[row + 1]
			table.insert(
				positions,
				if bent then Vector3.new(bends[index][1], y, bends[index][2]) else Vector3.new(x, y, 0)
			)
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
		width = width,
		height = height,
		openWidth = openWidth,
		openHeight = openHeight,
		vertices = vertices,
		normals = normals,
		uvs = uvs,
		colors = colors,
		xs = xs,
		ys = ys,
		shape = shape,
		bent = bent,
		scale = Grid.scale(openHeight),
		bends = bends,
		positionValues = positions,
		normalValues = table.create(#vertices, Vector3.zAxis),
		uvValues = table.create(#vertices, Vector2.zero),
		colorValues = table.create(#vertices, Config.SHADE_CREST),
		updates = 0,
		tint = nil,
	}
end

local function meshPart(mesh: EditableMesh, grid: Grid, first: number, last: number, name: string): MeshPart
	-- A flat mesh would give the part no depth and squash the relief, so it is measured with two corners pulled out.
	local a, b = mesh:GetPosition(first), mesh:GetPosition(last)
	-- The box is centred on the sheet's frame, so the part's middle is that frame's too.
	local halfX, halfZ = grid.width / 2, 1
	if grid.bent then
		halfX, halfZ = grid.shape.halfX + 1.5, grid.shape.halfZ + 1.5
	end
	mesh:SetPosition(first, Vector3.new(-halfX, grid.height / 2, halfZ))
	mesh:SetPosition(last, Vector3.new(halfX, -grid.height / 2, -halfZ))
	local part = AssetService:CreateMeshPartAsync(
		Content.fromObject(mesh),
		{ CollisionFidelity = Enum.CollisionFidelity.Box }
	)
	mesh:SetPosition(first, a)
	mesh:SetPosition(last, b)
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Archivable = false -- keeps it out of portal views, which would rebuild it every time it moves
	return part
end

-- A part showing this mesh. Yields.
function Grid.part(grid: Grid, name: string): MeshPart
	local part = meshPart(grid.mesh, grid, grid.vertices[1], grid.vertices[#grid.vertices], name)
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Config.DEEP
	return part
end

-- Gives a grid its see-through copy for the portals' colours. Yields.
function Grid.addTint(grid: Grid)
	local columns = #grid.xs
	local count = #grid.vertices
	local draft = AssetService:CreateEditableMesh()
	assert(draft, "no memory left for a portal mesh")
	local positions, colors, alphas = table.clone(grid.positionValues), {}, {}
	for index = 1, count do
		colors[index], alphas[index] = Color3.new(1, 1, 1), 0
	end
	local vertices = (draft :: any):BatchAdd(Enum.MeshAttribute.Vertex, positions) :: { number }
	local colorIds = (draft :: any):BatchAdd(Enum.MeshAttribute.Color, colors, alphas) :: { number }
	local function triangle(a: number, b: number, c: number)
		local face = draft:AddTriangle(vertices[a], vertices[b], vertices[c])
		draft:SetFaceColors(face, { colorIds[a], colorIds[b], colorIds[c] })
	end
	for row = 0, #grid.ys - 2 do
		for column = 1, columns - 1 do
			local a = row * columns + column
			local b = a + columns
			triangle(a, b, b + 1)
			triangle(a, b + 1, a + 1)
		end
	end
	local mesh = AssetService:CreateEditableMeshAsync(Content.fromObject(draft), { FixedSize = true })
	draft:Destroy()
	local part = meshPart(mesh, grid, vertices[1], vertices[count], "SheetTint")
	part.Material = Enum.Material.Neon
	part.Color = Color3.new(1, 1, 1)
	part.Transparency = 0.03 -- lets the points' own transparency show
	grid.tint = {
		mesh = mesh,
		part = part,
		points = vertices,
		ids = colorIds,
		positions = positions,
		colors = colors,
		alphas = alphas,
	}
end

-- Moves a grid to time t. Sines are taken per row and per column and combined, not per vertex.
function Grid.flow(
	grid: Grid,
	t: number,
	relief: number,
	variant: number,
	holes: { Hole }?,
	pulses: { Pulse }?
)
	local colors, shadeWaves = grid.colorValues, Config.SHADE_WAVES
	local xs, ys = grid.xs, grid.ys
	local positions, normals, uvs = grid.positionValues, grid.normalValues, grid.uvValues
	local span = Config.TEXTURE_SPAN
	local bend = Config.BEND
	-- Neighbours show another stretch of the same waves. Whole cells, so the voxels stay on their grid.
	local shiftX, shiftY = variant * 5, variant * 3
	local edgeLeft, edgeWidth = Config.EDGE_RELIEF, Config.EDGE_WIDTH
	local halfWidth, halfHeight = grid.openWidth / 2, grid.openHeight / 2
	local base, steep = Config.BASE, Config.RELIEF_SHADING
	local least, holeAt = Config.MIN_OFF_WALL - base, Config.HOLE_OFF_WALL - base
	local reach, flat = Config.RIM_REACH, Config.RIM_FLAT
	local bendIn, swirl, ripple = Config.RIM_BEND, Config.RIM_SWIRL, Config.RIM_RIPPLE
	local waveWidth, waveHeight = Config.WAVE_WIDTH, Config.WAVE_HEIGHT
	local tint = if holes or pulses then grid.tint else nil
	local cell = sqrt((grid.width / (#xs - 1)) ^ 2 + (grid.height / (#ys - 1)) ^ 2)
	-- A broad pad's swell and texture are larger and slower. Portals and waves from a hit keep their own size and time.
	local size = grid.scale
	local broad = size > 1
	local swellTime = if broad then t * Config.BROAD_SPEED else t
	local edgeBand = Config.BROAD_EDGE

	for w, wave in WAVES do
		local sines, cosines = columnSin[w], columnCos[w]
		for i, x in xs do
			sines[i], cosines[i] =
				sin(wave.across * (x / size + shiftX)), cos(wave.across * (x / size + shiftX))
		end
	end

	local shape, bends, bent = grid.shape, grid.bends, grid.bent
	local halfLength = grid.openWidth / 2
	local warp = Config.WARP * math.clamp((grid.openWidth / size - span) / span, 0, 1)
	local warpTime = swellTime * 0.21
	-- Where a point of the flat sheet goes: round the pad's pieces, and `z` out from whichever it is on.
	local function lay(column: number, x: number, px: number, py: number, z: number): Vector3
		if not bent then
			return Vector3.new(px, py, z)
		end
		local joint = bends[column]
		local bx, bz, nx, nz = joint[1], joint[2], joint[3], joint[4]
		if px ~= x then
			bx, bz, nx, nz = PortalPad.at(shape, px + halfLength)
		end
		return Vector3.new(bx + nx * z, py, bz + nz * z)
	end

	local index = 0
	for _, y in ys do
		local bendTurn = bend.up * (y / size + shiftY) + bend.speed * swellTime
		local bendNow, bendSlope = bend.height * sin(bendTurn), bend.height * bend.up * cos(bendTurn)
		for w, wave in WAVES do
			local turn = wave.up * (y / size + shiftY) - wave.speed * swellTime + bendNow
			rowSin[w], rowCos[w] = sin(turn), cos(turn)
		end
		-- Flat under the lip, rising from the wall part's edge inwards.
		local rowEdge = math.min(1, math.max(0, halfHeight - math.abs(y)) / edgeWidth + edgeLeft)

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
				slopeX += slope * wave.across / size
				slopeY += slope * (wave.up + bendSlope) / size
			end
			local edge = relief
				* rowEdge
				* math.min(1, math.max(0, halfWidth - math.abs(x)) / edgeWidth + edgeLeft)
			local z = math.max(least, height * edge)
			slopeX *= edge
			slopeY *= edge
			shade /= shadeTotal
			shade = shade * shade * (3 - 2 * shade)

			local px, py = x, y
			-- Where the texture is read: bent round the rims.
			local qx, qy = x, y
			-- The tint here: how much is left clear, the weight of each end, and how pale.
			local clear, weightA, weightB, pale = 1, 0, 0, 0
			local sunk = false
			-- A broad pad: how much of the full colour this point has, by the outline.
			local lift = 0
			if broad then
				lift = max(0, 1 - max(0, min(halfWidth - abs(x), halfHeight - abs(y))) / edgeBand)
			end
			if holes then
				for _, hole in holes do
					if hole.a < 0.2 then
						continue
					end
					local dx, dy = x - hole.x, y - hole.y
					local out = sqrt((dx / hole.a) ^ 2 + (dy / hole.b) ^ 2)
					local distance = (out - 1) * min(hole.a, hole.b)
					if broad then
						lift = max(lift, min(1, max(0, 1 - (distance - reach) / edgeBand)) * hole.strength)
					end
					if distance >= reach then
						continue
					end
					local near = 1 - max(distance, 0) / reach
					local pull = near * near * hole.strength
					local angle = atan2(dy / hole.b, dx / hole.a)
					local turn = if hole.slot == 1 then 1 else -1
					local stream = sin(3 * angle - 2.6 * t * turn + 2.2 * distance)
					local eddy = sin(5 * angle + 1.7 * t * turn - 3.1 * distance)

					-- Streaks of the colour that run along the oval and reach out into the pink.
					local amount = near * (0.95 + 0.65 * stream + 0.35 * eddy)
						- 0.18
						+ max(0, 0.5 - abs(distance))
					amount = min(max(amount, 0), 0.92) * hole.strength
					clear *= 1 - amount
					local weight = amount * amount
					if hole.slot == 1 then
						weightA += weight
					else
						weightB += weight
					end
					pale = max(pale, near * max(0, stream * eddy) * 0.7)

					-- The bands bend round the opening and run along it.
					local length = sqrt(dx * dx + dy * dy)
					if length > 0.05 then
						local nx, ny = dx / length, dy / length
						local along = swirl * pull * sin(2 * angle - 1.9 * t * turn + distance)
						qx += nx * bendIn * pull - ny * along
						qy += ny * bendIn * pull + nx * along
					end
					z += ripple * pull * sin(3.4 * distance - 5 * t)

					-- The liquid lies down against the wall at the rim, and parts inside it.
					if distance < flat then
						local away = max(0, distance / flat)
						z = holeAt + (z - holeAt) * away
						slopeX *= away
						slopeY *= away
					end
					if distance < -cell then
						sunk = true
					elseif distance < 0 and out > 1e-3 then
						px, py = hole.x + dx / out, hole.y + dy / out
					end
				end
			end
			if pulses then
				for _, pulse in pulses do
					local dx, dy = x - pulse.x, y - pulse.y
					local length = sqrt(dx * dx + dy * dy)
					local band = 1 - abs(length - pulse.front) / waveWidth
					if band <= 0 then
						continue
					end
					band = band * band * pulse.fade
					z += waveHeight * band
					shade = min(1, shade + band)
					lift = max(lift, band)
					if length > 0.05 then
						qx -= dx / length * band * 1.4
						qy -= dy / length * band * 1.4
					end
					local amount = min(band * 1.1, 0.9)
					clear *= 1 - amount
					if pulse.slot == 1 then
						weightA += amount * amount
					else
						weightB += amount * amount
					end
					pale = max(pale, band)
				end
			end

			-- Deep inside an opening: behind the wall's face, out of the view's way.
			if sunk then
				z = -1
			end

			if warp > 0 then
				local a, b = qx / size, qy / size
				qx += warp * size * sin(0.131 * a + 0.173 * b + warpTime)
				qy += warp * size * sin(0.097 * a - 0.229 * b - 0.8 * warpTime)
			end

			local u, v = (qx / size + shiftX) / span + 0.5, 0.5 - (qy / size + shiftY) / span

			if tint then
				local total = weightA + weightB
				local mix = if total > 0 then floor(weightB / total * MIXES + 0.5) else 0
				local hot = floor(min(pale, 1) * HOTS + 0.5)
				tint.positions[index] = lay(i, x, px, py, if sunk then z else z + 0.03)
				tint.colors[index] = tints[mix * (HOTS + 1) + hot + 1]
				tint.alphas[index] = 1 - clear
			end

			positions[index] = lay(i, x, px, py, z)
			local normal = Vector3.new(-slopeX * steep, -slopeY * steep, 1).Unit
			if bent then
				local joint = bends[i]
				local tx, tz = joint[5], joint[6]
				normal = Vector3.new(tx * normal.X - tz * normal.Z, normal.Y, tz * normal.X + tx * normal.Z)
			end
			normals[index] = normal
			uvs[index] = Vector2.new(u, v)
			local step = (math.clamp(shade, 0, 1) * SHADES + 0.5) // 1
			colors[index] = if broad
				then broadShades[(lift * LIFTS + 0.5) // 1 * (SHADES + 1) + step + 1]
				else shades[step + 1]
		end
	end
	grid.mesh:BatchSetValues(grid.vertices, positions)
	grid.mesh:BatchSetValues(grid.normals, normals)
	grid.mesh:BatchSetValues(grid.uvs, uvs)
	-- Shades change slowly, so they are sent every other time.
	grid.updates += 1
	if holes or pulses or grid.updates % 2 == 1 then
		grid.mesh:BatchSetValues(grid.colors, colors)
	end
	if tint then
		local mesh = tint.mesh :: any
		mesh:BatchSetValues(tint.points, tint.positions)
		mesh:BatchSetValues(tint.ids, tint.colors)
		mesh:BatchSetValues(tint.ids, tint.alphas)
	end
end

return Grid
