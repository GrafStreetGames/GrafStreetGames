--!strict
--!native
--!optimize 2
-- One liquid sheet as a mesh of a fixed size in studs: a grid of vertices riding travelling waves, with the same grid
-- bending the textures through its UVs. Openings cut into it lie flat against the wall.

local AssetService = game:GetService("AssetService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config.PortalSurface)

-- A placed portal in sheet space: its middle and half size.
export type Hole = { x: number, y: number, a: number, b: number }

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
	-- Reused every update, so animation creates no tables.
	positionValues: { Vector3 },
	normalValues: { Vector3 },
	uvValues: { Vector2 },
	colorValues: { Color3 },
	updates: number,
}

local sin, cos, sqrt = math.sin, math.cos, math.sqrt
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

local columnSin: { { number } } = {}
local columnCos: { { number } } = {}
for index = 1, #WAVES do
	columnSin[index], columnCos[index] = {}, {}
end
local rowSin, rowCos = table.create(#WAVES, 0), table.create(#WAVES, 0)

local Grid = {}

-- Yields.
function Grid.new(openWidth: number, openHeight: number, detail: Vector2): Grid
	local columns, rows = detail.X, detail.Y
	local width, height = openWidth + 2 * Config.LAP, openHeight + 2 * Config.LAP
	-- Players' devices only have room for about 8 open-ended meshes, but over 70 fixed-size ones (measured in a
	-- Studio playtest). So the grid is laid out in one and kept as a fixed-size copy, which keeps the same IDs.
	local draft = AssetService:CreateEditableMesh()
	assert(draft, "no memory left for a portal mesh")
	local xs, ys, positions, faces = {}, {}, {}, {}
	for column = 0, columns do
		table.insert(xs, (column / columns - 0.5) * width)
	end
	for row = 0, rows do
		table.insert(ys, (0.5 - row / rows) * height)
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
		positionValues = positions,
		normalValues = table.create(#vertices, Vector3.zAxis),
		uvValues = table.create(#vertices, Vector2.zero),
		colorValues = table.create(#vertices, Config.SHADE_CREST),
		updates = 0,
	}
end

-- A part showing this mesh. Yields.
function Grid.part(grid: Grid, name: string): MeshPart
	-- A flat mesh would give the part no depth and squash the relief, so it is measured with two corners pulled out.
	local mesh, first, last = grid.mesh, grid.vertices[1], grid.vertices[#grid.vertices]
	local a, b = mesh:GetPosition(first), mesh:GetPosition(last)
	local flatA, flatB = Vector3.new(a.X, a.Y, 0), Vector3.new(b.X, b.Y, 0)
	mesh:SetPosition(first, Vector3.new(-grid.width / 2, grid.height / 2, 1))
	mesh:SetPosition(last, Vector3.new(grid.width / 2, -grid.height / 2, -1))
	local part = AssetService:CreateMeshPartAsync(
		Content.fromObject(mesh),
		{ CollisionFidelity = Enum.CollisionFidelity.Box }
	)
	mesh:SetPosition(first, flatA)
	mesh:SetPosition(last, flatB)
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Archivable = false -- keeps it out of portal views, which would rebuild it every time it moves
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Config.DEEP
	return part
end

-- Moves a grid to time t. Sines are taken per row and per column and combined, not per vertex.
function Grid.flow(grid: Grid, t: number, relief: number, variant: number, holes: { Hole }?)
	local colors, shadeWaves = grid.colorValues, Config.SHADE_WAVES
	local xs, ys = grid.xs, grid.ys
	local positions, normals, uvs = grid.positionValues, grid.normalValues, grid.uvValues
	local span = math.max(Config.TEXTURE_SPAN, grid.width + 1.5, grid.height + 1.5)
	local bend = Config.BEND
	local scroll = (Config.FLOW_SPEED * t) % 1 - variant * 0.37
	local lift = variant * 0.29
	local edgeLeft, edgeWidth = Config.EDGE_RELIEF, Config.EDGE_WIDTH
	local halfWidth, halfHeight = grid.openWidth / 2, grid.openHeight / 2
	local base, steep = Config.BASE, Config.RELIEF_SHADING
	local least, holeAt = Config.MIN_OFF_WALL - base, Config.HOLE_OFF_WALL - base
	local moat, moatShade = Config.MOAT, Config.MOAT_SHADE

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
				slopeX += slope * wave.across
				slopeY += slope * (wave.up + bendSlope)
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
			if holes then
				for _, hole in holes do
					local dx, dy = px - hole.x, py - hole.y
					local out = sqrt((dx / hole.a) ^ 2 + (dy / hole.b) ^ 2)
					local distance = (out - 1) * math.min(hole.a, hole.b)
					if distance < moat then
						-- Points inside the oval fold out onto it, so its edge is exact at any grid size.
						if out < 1 then
							if out < 1e-3 then
								px = hole.x + hole.a
							else
								px, py = hole.x + dx / out, hole.y + dy / out
							end
							distance = 0
						end
						local away = math.max(0, distance / moat)
						away = away * away * (3 - 2 * away)
						z = holeAt + (z - holeAt) * away
						slopeX *= away
						slopeY *= away
						shade = moatShade + (shade - moatShade) * away
					end
				end
			end

			-- From where the point ended up, so the folded ones don't smear the texture.
			local u0, v1 = px / span + 0.5, 0.5 - py / span
			local u = u0 - scroll + rowShift + 0.018 * sin(9.3 * u0 + 4 * v1 - 0.9 * t) + 0.03 * height
			local v = v1 + lift + 0.034 * sin(4.7 * u0 - 0.8 * t) + 0.016 * sin(8.1 * v1 + 5 * u0 + 0.6 * t)

			positions[index] = Vector3.new(px, py, z)
			normals[index] = Vector3.new(-slopeX * steep, -slopeY * steep, 1).Unit
			uvs[index] = Vector2.new(u, v)
			colors[index] = shades[(math.clamp(shade, 0, 1) * SHADES + 0.5) // 1 + 1]
		end
	end
	grid.mesh:BatchSetValues(grid.vertices, positions)
	grid.mesh:BatchSetValues(grid.normals, normals)
	grid.mesh:BatchSetValues(grid.uvs, uvs)
	-- Shades change slowly, so they are sent every other time.
	grid.updates += 1
	if holes or grid.updates % 2 == 1 then
		grid.mesh:BatchSetValues(grid.colors, colors)
	end
end

return Grid
