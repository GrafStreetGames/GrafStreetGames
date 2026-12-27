--!strict
--!native
-- The moving energy of a portal, drawn as meshes whose points, colours and transparency change every frame:
-- a ring, and a disc that fills the opening when there is no view through it.
-- Every portal with the same end shares the same two meshes, so ten portals cost no more to animate than one.
--
-- EditableMesh needs "Enable Mesh / Image APIs" switched on in a published experience's settings.

local AssetService = game:GetService("AssetService")

local Config = game:GetService("ReplicatedStorage").Shared.Config
local PortalView = require(Config.PortalView)
local Portals = require(Config.Portals)

export type Slot = "A" | "B"
export type Energy = {
	content: Content,
	-- How far the middle of the mesh stands in front of the wall. Transparent things are drawn in order of distance to
	-- their middle, so this puts the ring over the disc, and both over the view.
	lift: number,
	animate: (time: number) -> (),
}

local PortalEnergy = {}

-- The meshes' own size around an opening of Portals.Size: it leaves room for the halo and the longest licks.
PortalEnergy.Extent = Vector3.new(Portals.Size.X + 6, Portals.Size.Y + 6, 1.6)

local HALF = Portals.Size / 2
local RING_LIFT, DISC_LIFT = 0.75, 0.4
local TAU = math.pi * 2
local RING_STEPS = 120
local DISC_STEPS, DISC_ROWS = 72, 18

local WHITE = Color3.new(1, 1, 1)

-- One value on a grid that wraps around, `rows` out from the centre by `steps` around.
type Grid = {
	positions: { Vector3 },
	colors: { Color3 },
	alphas: { number },
	content: Content,
	flush: () -> (),
}

-- `strips` lists which neighbouring rows are joined.
local function newGrid(rows: number, steps: number, strips: { number }): Grid
	local mesh = AssetService:CreateEditableMesh()
	local count = rows * steps
	local positions: { Vector3 }, colors: { Color3 }, alphas: { number } = {}, {}, table.create(count, 0)
	for index = 1, count do
		-- Spread out at first: triangles without area are refused.
		local row, step = (index - 1) // steps, (index - 1) % steps
		local angle = step / steps * TAU
		positions[index] = Vector3.new(math.cos(angle), math.sin(angle), 0) * (row + 1) * 0.1
		colors[index] = WHITE
	end
	-- Four invisible corners keep the mesh's bounds, and so its scale, fixed while everything else moves.
	local half = PortalEnergy.Extent / 2
	for _, corner in
		{ Vector3.new(-1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, 1) }
	do
		table.insert(positions, corner * half)
		table.insert(colors, WHITE)
		table.insert(alphas, 0)
	end
	local vertices = (mesh :: any):BatchAdd(Enum.MeshAttribute.Vertex, positions) :: { number }
	local colorIds = (mesh :: any):BatchAdd(Enum.MeshAttribute.Color, colors, alphas) :: { number }
	local function triangle(a: number, b: number, c: number)
		local face = mesh:AddTriangle(vertices[a], vertices[b], vertices[c])
		mesh:SetFaceColors(face, { colorIds[a], colorIds[b], colorIds[c] })
	end
	for _, row in strips do
		for step = 0, steps - 1 do
			local nextStep = (step + 1) % steps
			local inner, outer = row * steps + 1, (row + 1) * steps + 1
			triangle(inner + step, inner + nextStep, outer + nextStep)
			triangle(inner + step, outer + nextStep, outer + step)
		end
	end
	triangle(count + 1, count + 2, count + 3)
	triangle(count + 1, count + 3, count + 4)
	-- A mesh that can still grow is charged at the largest size against the memory every EditableMesh on this client
	-- shares, which leaves none for the weapons. One of fixed size only pays for what it holds.
	local growing = mesh
	mesh = AssetService:CreateEditableMeshAsync(Content.fromObject(growing), { FixedSize = true })
	growing:Destroy()
	vertices, colorIds = mesh:GetVertices() :: { number }, mesh:GetColors() :: { number }
	return {
		positions = positions,
		colors = colors,
		alphas = alphas,
		content = Content.fromObject(mesh),
		flush = function()
			(mesh :: any):BatchSetValues(vertices, positions);
			(mesh :: any):BatchSetValues(colorIds, colors);
			(mesh :: any):BatchSetValues(colorIds, alphas)
		end,
	}
end

-- Points around the opening's edge at even distances, and which way is out at each. Spacing them by angle instead would
-- make the energy race past the top and bottom of an oval.
local RIM: { Vector3 }, OUT: { Vector3 } = {}, {}
do
	local FINE = 2048
	local function edge(index: number): Vector3
		local angle = index / FINE * TAU
		return Vector3.new(math.cos(angle) * HALF.X, math.sin(angle) * HALF.Y, 0)
	end
	local lengths = { [0] = 0 }
	for index = 1, FINE do
		lengths[index] = lengths[index - 1] + (edge(index) - edge(index - 1)).Magnitude
	end
	local index = 0
	for step = 0, RING_STEPS - 1 do
		while lengths[index] < lengths[FINE] * step / RING_STEPS do
			index += 1
		end
		local point = edge(index)
		RIM[step] = point
		OUT[step] = Vector3.new(point.X / HALF.X ^ 2, point.Y / HALF.Y ^ 2, 0).Unit
	end
end

-- Rows of the ring, from the inside out. Each layer is its own strip at its own depth, which gives the parallax.
local FILM, BODY, VEIL, HALO, CORE, STRANDS = 0, 3, 8, 11, 14, 19
local STRAND_COUNT = 3
local RING_ROWS = STRANDS + STRAND_COUNT * 3
local RING_STRIPS = { 0, 1, 3, 4, 5, 6, 8, 9, 11, 12, 14, 15, 16, 17 }
for strand = 0, STRAND_COUNT - 1 do
	table.insert(RING_STRIPS, STRANDS + strand * 3)
	table.insert(RING_STRIPS, STRANDS + strand * 3 + 1)
end

function PortalEnergy.ring(slot: Slot): Energy
	local look = if slot == "A" then PortalView.EndA else PortalView.EndB
	local grid = newGrid(RING_ROWS, RING_STEPS, RING_STRIPS)
	local positions, colors, alphas = grid.positions, grid.colors, grid.alphas
	local flow, surges = look.Flow, look.Surges
	local deep, body, hot = look.Deep, look.Body, look.Hot

	local function animate(time: number)
		for step = 0, RING_STEPS - 1 do
			local angle = step / RING_STEPS * TAU
			-- The same directions carried round by the flow, so shapes travel along the rim.
			local near, far = angle - flow * time * 1.1, angle - flow * time * 1.9
			local nearX, nearY = math.cos(near), math.sin(near)
			local farX, farY = math.cos(far), math.sin(far)

			-- End B gathers into surges with thin stretches between them. End A stays whole.
			local surge = 1
			if surges > 0 then
				local wave = 0.5 + 0.5 * math.cos(surges * (angle - flow * time * 1.4))
				surge = 0.06 + 0.94 * wave * wave * (3 - 2 * wave)
			end
			local slow = math.noise(nearX * 1.7, nearY * 1.7, time * 0.35)
			local quick = math.noise(farX * 4.2, farY * 4.2, time * 0.9)
			local fine = math.noise(farX * 9, farY * 9, time * 1.6)
			local lick = math.max(0, 0.3 + slow * 0.9 + quick * 0.9) * surge
			local lick2 = math.max(0, 0.25 - slow * 0.8 + fine * 1.1) * surge
			local streak = math.clamp(0.5 + fine * 1.4, 0, 1) * surge

			local function put(row: number, out: number, depth: number, color: Color3, alpha: number)
				-- Energy further out trails behind the flow, so licks are swept back along the rim.
				local back = -flow * math.max(0, out - 0.3) * 0.28 * RING_STEPS / TAU
				local whole = math.floor(back)
				local from, to = (step + whole) % RING_STEPS, (step + whole + 1) % RING_STEPS
				local rim = RIM[from]:Lerp(RIM[to], back - whole)
				local outward = OUT[from]:Lerp(OUT[to], back - whole)
				local index = row * RING_STEPS + step + 1
				positions[index] = rim + outward * out + Vector3.new(0, 0, RING_LIFT - depth)
				colors[index] = color
				alphas[index] = alpha
			end

			-- A thin liquid film hugging the inside of the rim.
			put(FILM, -0.5 - quick * 0.5, 0.1, deep, 0)
			put(FILM + 1, -0.16 - quick * 0.2, 0.12, body, 0.2 * surge + 0.04)
			put(FILM + 2, 0, 0.14, body, 0.6)

			-- Layers inside one mesh are drawn in no fixed order, so the ones that must stand out don't sit over each other.
			-- The tube of the rim: dark enough inside that the strands stand out against it.
			put(BODY, 0.16, 0.12, body, 0.55)
			put(BODY + 1, 0.23, 0.18, deep:Lerp(body, streak), 0.7)
			put(BODY + 2, 0.33 + 0.05 * quick, 0.18, deep:Lerp(body, 1 - streak), 0.65)
			put(BODY + 3, 0.44 + lick * 0.4, 0.14, body, 0.2 + 0.4 * surge)
			put(BODY + 4, 0.6 + lick * 1.35, 0.05, deep, 0)

			put(VEIL, 0.2, 0.42, body, 0)
			put(VEIL + 1, 0.26 + lick2 * 0.3, 0.5 + 0.15 * fine, body:Lerp(hot, 0.4), 0.55 * lick2)
			put(VEIL + 2, 0.4 + lick2 * 1.1, 0.36, body, 0)

			put(HALO, 0.16, 0.02, body, 0.5)
			put(HALO + 1, 1 + lick * 0.3, 0.02, deep, 0.2)
			put(HALO + 2, 2.5, 0.02, deep, 0)

			-- The hot line at the very edge of the opening. Nothing else reaches into its band.
			local heat = surge
			local edge = 0.07 + 0.02 * quick + 0.02 * fine
			local thick = 0.03 + 0.03 * heat * math.clamp(0.6 + quick + fine, 0, 1)
			local glow = body:Lerp(hot, heat)
			put(CORE, -0.15, 0.2, body, 0.35)
			put(CORE + 1, edge - thick, 0.24, glow, 1)
			put(CORE + 2, edge + thick, 0.24, glow, 1)
			put(CORE + 3, 0.17, 0.2, body, 0.8)
			put(CORE + 4, 0.2, 0.2, body, 0)

			-- Bright strands braided around the rim, each passing in front of and behind the others.
			for strand = 0, STRAND_COUNT - 1 do
				local twist = TAU * strand / STRAND_COUNT + look.Twists * angle - flow * time * 3 + slow * 1.5
				local round = math.sin(twist)
				local center = 0.36 + 0.14 * math.cos(twist) + 0.04 * quick
				local depth = 0.3 + 0.14 * round
				local front = 0.5 + 0.5 * round
				local width = (0.035 + 0.045 * front + 0.05 * math.max(0, fine)) * (0.35 + 0.65 * surge)
				local shine = (0.25 + 0.75 * front) * (0.25 + 0.75 * surge)
				local row = STRANDS + strand * 3
				put(row, center - width, depth, body, 0)
				put(row + 1, center, depth, body:Lerp(hot, shine), 0.3 + 0.7 * shine)
				put(row + 2, center + width, depth, body, 0)
			end
		end
		grid.flush()
	end

	return { content = grid.content, lift = RING_LIFT, animate = animate }
end

local DISC_TWIST = 2.6 -- radians the currents wind round between the rim and the middle

function PortalEnergy.disc(slot: Slot): Energy
	local look = if slot == "A" then PortalView.EndA else PortalView.EndB
	local strips = {}
	for row = 0, DISC_ROWS - 2 do
		table.insert(strips, row)
	end
	local grid = newGrid(DISC_ROWS, DISC_STEPS, strips)
	local positions, colors, alphas = grid.positions, grid.colors, grid.alphas
	local flow, deep, body, hot = look.Flow, look.Deep, look.Body, look.Hot
	local dark = deep:Lerp(Color3.new(), 0.6)

	local function animate(time: number)
		for row = 0, DISC_ROWS - 1 do
			local out = (row + 0.04) / (DISC_ROWS - 1 + 0.04)
			for step = 0, DISC_STEPS - 1 do
				-- The mesh itself is wound, so its edges run along the currents and don't cut across them.
				local along = step / DISC_STEPS * TAU
				local angle = along + flow * ((1 - out) * DISC_TWIST + time * 0.5)
				local x, y = math.cos(along) * (0.4 + out), math.sin(along) * (0.4 + out)
				local swell = math.noise(x * 1.6, y * 1.6, time * 0.3 - out)
				local current = 0.5 + 0.5 * math.sin(3 * along + swell * 7 - time * 0.9)
				local ripple = math.noise(x * 3.4 + swell, y * 3.4, time * 0.7 - out * 2)
				local crest = math.clamp(current * current * 0.8 + ripple * 0.7 + swell * 0.3, 0, 1)
				local color = if crest < 0.4
					then dark:Lerp(deep, crest * 2.5)
					elseif crest < 0.8 then deep:Lerp(body, (crest - 0.4) * 2.5)
					else body:Lerp(hot, (crest - 0.8) * 2)
				local index = row * DISC_STEPS + step + 1
				positions[index] = Vector3.new(
					math.cos(angle) * out * HALF.X,
					math.sin(angle) * out * HALF.Y,
					DISC_LIFT - 0.08 - 0.35 * crest * out * (1 - out * 0.6)
				)
				colors[index] = color
				alphas[index] = 1
			end
		end
		grid.flush()
	end

	return { content = grid.content, lift = DISC_LIFT, animate = animate }
end

return PortalEnergy
