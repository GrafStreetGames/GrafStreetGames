--!strict
--!native
-- The moving energy of a portal, in the city's voxel language: flat cells of light in a few violet tones. A ring of
-- cells round a thin neon line, and a fill of cells with a wave rolling across it for when there is no view through.
-- Every portal with the same end shares the same two meshes, so ten portals cost no more to animate than one.
--
-- EditableMesh needs "Enable Mesh / Image APIs" switched on in a published experience's settings.

-- NEW ORDER from the owner, 2026-12-27 15:50: see the end of CLAUDE.local.md in this worktree. Outlines flow like liquid, slot A blue
-- and slot B orange, no square cells, and the pink pad stays whole round the portal. Delete this note when it is done.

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

-- The meshes' own size around an opening of Portals.Size: it leaves room for the cells that stick out.
PortalEnergy.Extent = Vector3.new(Portals.Size.X + 6, Portals.Size.Y + 6, 1.6)

local HALF = Portals.Size / 2
local RING_LIFT, DISC_LIFT = 0.75, 0.4
local TAU = math.pi * 2
local CELL = 0.36 -- studs: one voxel of light
local LINE_STEPS = 96

-- A cell is a square of its own with one colour, so its edges stay hard. `rim` cells follow the thin line instead.
type Cell = { x: number, y: number, out: number, angle: number }

type Mesh = {
	content: Content,
	colors: { Color3 },
	alphas: { number },
	flush: () -> (),
}

-- Each quad is four corners and gets one colour. Transparency and colour change later, the points never do.
local function newMesh(quads: { { Vector3 } }): Mesh
	local mesh = AssetService:CreateEditableMesh()
	local positions: { Vector3 }, colors: { Color3 }, alphas: { number } = {}, {}, {}
	for index, quad in quads do
		for _, corner in quad do
			table.insert(positions, corner)
		end
		colors[index], alphas[index] = Color3.new(1, 1, 1), 0
	end
	-- Four invisible corners keep the mesh's bounds, and so its scale, fixed.
	local half = PortalEnergy.Extent / 2
	for _, corner in
		{ Vector3.new(-1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, 1) }
	do
		table.insert(positions, corner * half)
	end
	local hidden = #quads + 1
	colors[hidden], alphas[hidden] = Color3.new(), 0
	local vertices = (mesh :: any):BatchAdd(Enum.MeshAttribute.Vertex, positions) :: { number }
	local colorIds = (mesh :: any):BatchAdd(Enum.MeshAttribute.Color, colors, alphas) :: { number }
	local function triangle(a: number, b: number, c: number, color: number)
		local face = mesh:AddTriangle(vertices[a], vertices[b], vertices[c])
		mesh:SetFaceColors(face, { color, color, color })
	end
	for index = 0, hidden - 1 do
		local at = index * 4
		triangle(at + 1, at + 2, at + 3, colorIds[index + 1])
		triangle(at + 1, at + 3, at + 4, colorIds[index + 1])
	end
	-- A mesh of fixed size only pays for what it holds against the memory every EditableMesh on this client shares.
	local growing = mesh
	mesh = AssetService:CreateEditableMeshAsync(Content.fromObject(growing), { FixedSize = true })
	growing:Destroy()
	return {
		content = Content.fromObject(mesh),
		colors = colors,
		alphas = alphas,
		flush = function()
			(mesh :: any):BatchSetValues(colorIds, colors);
			(mesh :: any):BatchSetValues(colorIds, alphas)
		end,
	}
end

-- The cells of the city's grid whose middle lies in a band round the opening's edge: `out` is studs outside it.
local function cellsBetween(least: number, most: number): { Cell }
	local found = {}
	local across, up = math.ceil((HALF.X + most) / CELL), math.ceil((HALF.Y + most) / CELL)
	for row = -up, up - 1 do
		for column = -across, across - 1 do
			local x, y = (column + 0.5) * CELL, (row + 0.5) * CELL
			local scaled = math.sqrt((x / HALF.X) ^ 2 + (y / HALF.Y) ^ 2)
			local radius = math.sqrt(x * x + y * y)
			local out = if scaled > 0 then radius - radius / scaled else -HALF.X
			if out >= least and out < most then
				table.insert(found, { x = x, y = y, out = out, angle = math.atan2(y / HALF.Y, x / HALF.X) })
			end
		end
	end
	return found
end

local function square(x: number, y: number, z: number): { Vector3 }
	local h = CELL / 2
	return {
		Vector3.new(x - h, y - h, z),
		Vector3.new(x + h, y - h, z),
		Vector3.new(x + h, y + h, z),
		Vector3.new(x - h, y + h, z),
	}
end

function PortalEnergy.ring(slot: Slot): Energy
	local look = if slot == "A" then PortalView.EndA else PortalView.EndB
	local flow, surges = look.Flow, look.Surges
	local deep, body, hot = look.Deep, look.Body, look.Hot
	local cells = cellsBetween(0.05, 1.25)
	local quads = {}
	-- The thin neon line at the very edge of the opening.
	local function edge(step: number, out: number): Vector3
		local angle = step / LINE_STEPS * TAU
		local point = Vector3.new(math.cos(angle) * HALF.X, math.sin(angle) * HALF.Y, RING_LIFT - 0.22)
		local normal = Vector3.new(point.X / HALF.X ^ 2, point.Y / HALF.Y ^ 2, 0).Unit
		return point + normal * out
	end
	for step = 0, LINE_STEPS - 1 do
		table.insert(
			quads,
			{ edge(step, -0.07), edge(step, 0.11), edge(step + 1, 0.11), edge(step + 1, -0.07) }
		)
	end
	for _, cell in cells do
		table.insert(quads, square(cell.x, cell.y, RING_LIFT - 0.34))
	end
	local mesh = newMesh(quads)
	local colors, alphas = mesh.colors, mesh.alphas

	-- How strong the ring is at an angle. End B gathers into surges with gaps, end A stays whole.
	local function surge(angle: number, time: number): number
		if surges == 0 then
			return 1
		end
		local wave = 0.5 + 0.5 * math.cos(surges * (angle - flow * time * 1.4))
		return if wave > 0.6 then 1 elseif wave > 0.25 then 0.55 else 0.08
	end

	local function animate(time: number)
		for step = 0, LINE_STEPS - 1 do
			local angle = step / LINE_STEPS * TAU
			local run = math.sin(5 * angle - flow * time * 5)
			local power = surge(angle, time)
			colors[step + 1] = if run > 0.55 and power > 0.5 then hot elseif power > 0.5 then body else deep
			alphas[step + 1] = if power > 0.5 then 1 else 0.6
		end
		for index, cell in cells do
			local angle = cell.angle
			-- Two waves run round the rim in opposite senses, so the licks keep changing shape.
			local lick = 0.55
				+ 0.3 * math.sin(3 * angle - flow * time * 3.1)
				+ 0.22 * math.sin(7 * angle + flow * time * 1.7 + cell.out * 3)
			local power = surge(angle, time) * lick - cell.out * 0.62
			local at = LINE_STEPS + index
			if power > 0.42 then
				colors[at], alphas[at] = hot:Lerp(body, 0.55), 0.95
			elseif power > 0.2 then
				colors[at], alphas[at] = body, 0.85
			elseif power > 0 then
				colors[at], alphas[at] = deep, 0.7
			else
				alphas[at] = 0
			end
		end
		mesh.flush()
	end

	return { content = mesh.content, lift = RING_LIFT, animate = animate }
end

function PortalEnergy.disc(slot: Slot): Energy
	local look = if slot == "A" then PortalView.EndA else PortalView.EndB
	local flow, deep, body, hot = look.Flow, look.Deep, look.Body, look.Hot
	local dark = deep:Lerp(Color3.new(), 0.6)
	local cells = cellsBetween(-HALF.X - 1, 0.05)
	local quads = {}
	for _, cell in cells do
		table.insert(quads, square(cell.x, cell.y, DISC_LIFT - 0.3))
	end
	local mesh = newMesh(quads)
	local colors, alphas = mesh.colors, mesh.alphas
	local tones = { dark, dark:Lerp(deep, 0.6), deep, deep:Lerp(body, 0.55) }

	local function level(x: number, y: number, time: number): number
		-- A wave rolling to one side (end A) or the other (end B): no middle anywhere.
		local turn = 1.5 * flow * x + 0.7 * y - 2.4 * time + 0.9 * math.sin(0.8 * y + 0.9 * time)
		local swell = math.sin(turn) + 0.35 * math.sin(2.3 * flow * x - 1.9 * y - 3.1 * time)
		return math.clamp((swell + 1.35) // 0.675 + 1, 1, 4)
	end

	local function animate(time: number)
		for index, cell in cells do
			local here = level(cell.x, cell.y, time)
			-- The front of each band is a line of bright cells.
			local front = here >= 3 and level(cell.x + CELL * flow, cell.y, time) < here
			colors[index] = if front then (if here == 4 then hot:Lerp(body, 0.4) else body) else tones[here]
			alphas[index] = 1
		end
		mesh.flush()
	end

	return { content = mesh.content, lift = DISC_LIFT, animate = animate }
end

return PortalEnergy
