--!strict
--!native
-- The moving energy of a portal, drawn as meshes whose points, colours and transparency change every frame:
-- a ring, and a disc that fills the opening when there is no view through it.
-- Every portal with the same end shares the same two meshes, so ten portals cost no more to animate than one.
--
-- EditableMesh needs "Enable Mesh / Image APIs" switched on in a published experience's settings.

local AssetService = game:GetService("AssetService")

local PortalView = require(game:GetService("ReplicatedStorage").Shared.Config.PortalView)

export type Slot = "A" | "B"
export type Energy = {
	content: Content,
	animate: (time: number) -> (),
}

local PortalEnergy = {}

PortalEnergy.Radius = 4 -- the meshes are modelled at this size, then scaled to the opening
PortalEnergy.Extent = Vector3.new(14, 14, 1.6) -- room for the halo and the longest licks

local RADIUS = PortalEnergy.Radius
local TAU = math.pi * 2
local RING_STEPS = 112
local DISC_STEPS, DISC_ROWS = 80, 14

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

-- Rows of the ring, from the inside out. Each layer is its own strip at its own depth, which gives the parallax.
local FILM, BODY, VEIL, CORE, HALO = 0, 3, 7, 10, 13
local RING_ROWS = 16
local RING_STRIPS = { 0, 1, 3, 4, 5, 7, 8, 10, 11, 13, 14 }

function PortalEnergy.ring(slot: Slot): Energy
	local look = if slot == "A" then PortalView.EndA else PortalView.EndB
	local grid = newGrid(RING_ROWS, RING_STEPS, RING_STRIPS)
	local positions, colors, alphas = grid.positions, grid.colors, grid.alphas
	local flow, surges = look.Flow, look.Surges
	local deep, body, hot = look.Deep, look.Body, look.Hot

	local function animate(time: number)
		for step = 0, RING_STEPS - 1 do
			local angle = step / RING_STEPS * TAU
			local cos, sin = math.cos(angle), math.sin(angle)
			-- The same directions carried round by the flow, so shapes travel along the rim.
			local near, far = angle - flow * time * 1.1, angle - flow * time * 1.9
			local nearX, nearY = math.cos(near), math.sin(near)
			local farX, farY = math.cos(far), math.sin(far)

			-- End B gathers into surges with thin stretches between them. End A stays whole.
			local surge = 1
			if surges > 0 then
				local wave = 0.5 + 0.5 * math.cos(surges * (angle - flow * time * 1.4))
				surge = 0.22 + 0.78 * wave * wave * (3 - 2 * wave)
			end
			local slow = math.noise(nearX * 1.7, nearY * 1.7, time * 0.35)
			local quick = math.noise(farX * 4.2, farY * 4.2, time * 0.9)
			local fine = math.noise(farX * 9, farY * 9, time * 1.6)
			local lick = math.max(0, 0.35 + slow * 0.9 + quick * 0.8) * surge
			local lick2 = math.max(0, 0.3 - slow * 0.8 + fine * 0.9) * surge

			local function put(row: number, radius: number, depth: number, color: Color3, alpha: number)
				-- Energy further out trails behind the flow, so licks are swept back along the rim.
				local sweep = -flow * math.max(0, radius - RADIUS) * 0.2
				local x, y = cos, sin
				if sweep ~= 0 then
					local cosSweep, sinSweep = math.cos(sweep), math.sin(sweep)
					x, y = cos * cosSweep - sin * sinSweep, sin * cosSweep + cos * sinSweep
				end
				local index = row * RING_STEPS + step + 1
				positions[index] = Vector3.new(x * radius, y * radius, -depth)
				colors[index] = color
				alphas[index] = alpha
			end

			-- A thin liquid film hugging the inside of the rim.
			put(FILM, RADIUS - 0.62 - quick * 0.5, 0.1, deep, 0)
			put(FILM + 1, RADIUS - 0.2 - quick * 0.22, 0.12, body, 0.16 * surge + 0.05)
			put(FILM + 2, RADIUS + 0.02, 0.14, body, 0.6)

			put(BODY, RADIUS - 0.01, 0.14, body, 0.85)
			put(BODY + 1, RADIUS + 0.14 + 0.06 * quick, 0.2 + 0.1 * slow, body:Lerp(hot, 0.35 * surge), 0.95)
			put(BODY + 2, RADIUS + 0.26 + lick * 0.35, 0.16, body, 0.35 + 0.35 * surge)
			put(BODY + 3, RADIUS + 0.42 + lick * 1.25, 0.05, deep, 0)

			put(VEIL, RADIUS + 0.06, 0.42, body, 0)
			put(VEIL + 1, RADIUS + 0.2 + lick2 * 0.25, 0.5 + 0.15 * fine, hot, 0.3 * lick2)
			put(VEIL + 2, RADIUS + 0.34 + lick2 * 0.85, 0.36, body, 0)

			local center = RADIUS + 0.09 + 0.05 * quick + 0.03 * fine
			local width = (0.035 + 0.05 * math.max(0, 0.5 + quick)) * (0.5 + 0.5 * surge)
			put(CORE, center - width * 1.8, 0.28, body, 0)
			put(CORE + 1, center, 0.3 + 0.08 * slow, hot, 0.35 + 0.65 * surge)
			put(CORE + 2, center + width * 1.8, 0.28, body, 0)

			put(HALO, RADIUS + 0.05, 0.02, deep, 0.42)
			put(HALO + 1, RADIUS + 0.9 + lick * 0.3, 0.02, deep, 0.15)
			put(HALO + 2, RADIUS + 2.5, 0.02, deep, 0)
		end
		grid.flush()
	end

	return { content = grid.content, animate = animate }
end

function PortalEnergy.disc(slot: Slot): Energy
	local look = if slot == "A" then PortalView.EndA else PortalView.EndB
	local strips = {}
	for row = 0, DISC_ROWS - 2 do
		table.insert(strips, row)
	end
	local grid = newGrid(DISC_ROWS, DISC_STEPS, strips)
	local positions, colors, alphas = grid.positions, grid.colors, grid.alphas
	local flow = look.Flow
	local dark = look.Deep:Lerp(Color3.new(), 0.72)

	local function animate(time: number)
		for row = 0, DISC_ROWS - 1 do
			local out = (row + 0.04) / (DISC_ROWS - 1 + 0.04)
			local radius = out * RADIUS
			for step = 0, DISC_STEPS - 1 do
				local angle = step / DISC_STEPS * TAU
				local cos, sin = math.cos(angle), math.sin(angle)
				-- Currents wind inwards and shear against each other, like liquid going down a wide drain.
				local wound = angle - flow * (time * 0.55 + (1 - out) * 2.6)
				local x, y = math.cos(wound) * out, math.sin(wound) * out
				local swell = math.noise(x * 1.9, y * 1.9, time * 0.3)
				local current = math.sin(3 * wound + swell * 6 + time * flow * 0.8) * 0.5 + 0.5
				local ripple = math.noise(x * 4.5 + swell, y * 4.5 - swell, time * 0.6)
				local crest = math.clamp(current * current * 0.75 + ripple * 0.7 + swell * 0.4, 0, 1)
					* (0.25 + 0.75 * out)
				local color = if crest < 0.5
					then dark:Lerp(look.Deep, crest * 2)
					else look.Deep:Lerp(look.Body, crest * 2 - 1)
				local index = row * DISC_STEPS + step + 1
				positions[index] =
					Vector3.new(cos * radius, sin * radius, -0.08 - 0.3 * crest * (1 - out * 0.6))
				colors[index] = color
				alphas[index] = 1
			end
		end
		grid.flush()
	end

	return { content = grid.content, animate = animate }
end

return PortalEnergy
