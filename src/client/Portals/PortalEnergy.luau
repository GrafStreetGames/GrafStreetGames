--!strict
--!native
--!optimize 2
-- The moving liquid of a placed portal, in the slot's colour: a smooth band of light that flows round the oval with a
-- pale thin core, two layers at different speeds and a few licks running out into the pad, and a rolling fill for
-- when there is no view through. Nothing turns about the middle.
-- Every portal with the same end shares the same two meshes, so ten portals cost no more to animate than one.
--
-- EditableMesh needs "Enable Mesh / Image APIs" switched on in a published experience's settings.

local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")

local Config = game:GetService("ReplicatedStorage").Shared.Config
local PortalView = require(Config.PortalView)
local Portals = require(Config.Portals)

export type Slot = "A" | "B"
export type Energy = {
	content: Content,
	-- How far the middle of the mesh stands in front of the wall. Transparent things are drawn in order of distance to
	-- their middle, so this puts the band over the disc, and both over the view.
	lift: number,
	animate: (time: number) -> (),
}

local PortalEnergy = {}

-- The meshes' own size around an opening of Portals.Size: it leaves room for the licks.
PortalEnergy.Extent = Vector3.new(Portals.Size.X + 6, Portals.Size.Y + 6, 1.6)

local HALF = Portals.Size / 2
local RING_LIFT, DISC_LIFT = 0.75, 0.4
local TAU = math.pi * 2
local ANGLES = 88 -- points round the oval
local DISC_COLUMNS, DISC_ROWS = 14, 20
local SHADES = 32
local sin = math.sin

type Mesh = {
	content: Content,
	positions: { Vector3 },
	colors: { Color3 },
	alphas: { number },
	flush: () -> (),
}

-- A strip of `rows` x `columns` points, each with its own colour and transparency. `closed` joins the last column to
-- the first. Every `bands` rows start a new strip, not joined to the one before.
local function newMesh(rows: number, columns: number, closed: boolean, bands: { number }): Mesh
	local growing = AssetService:CreateEditableMesh()
	local count = rows * columns
	local positions: { Vector3 }, colors: { Color3 }, alphas: { number } = {}, {}, {}
	for index = 1, count do
		positions[index], colors[index], alphas[index] = Vector3.zero, Color3.new(1, 1, 1), 0
	end
	-- Four invisible corners keep the mesh's bounds, and so its scale, fixed.
	local half = PortalEnergy.Extent / 2
	local all = table.clone(positions)
	for _, corner in
		{ Vector3.new(-1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, 1) }
	do
		table.insert(all, corner * half)
	end
	local allColors, allAlphas = table.clone(colors), table.clone(alphas)
	for index = count + 1, #all do
		allColors[index], allAlphas[index] = Color3.new(), 0
	end
	local vertices = (growing :: any):BatchAdd(Enum.MeshAttribute.Vertex, all) :: { number }
	local colorIds = (growing :: any):BatchAdd(Enum.MeshAttribute.Color, allColors, allAlphas) :: { number }
	local function triangle(a: number, b: number, c: number)
		local face = growing:AddTriangle(vertices[a], vertices[b], vertices[c])
		growing:SetFaceColors(face, { colorIds[a], colorIds[b], colorIds[c] })
	end
	local row = 0
	for _, band in bands do
		for inner = row, row + band - 2 do
			for column = 0, columns - (if closed then 1 else 2) do
				local a = inner * columns + column + 1
				local b = inner * columns + (column + 1) % columns + 1
				triangle(a, a + columns, b + columns)
				triangle(a, b + columns, b)
			end
		end
		row += band
	end
	triangle(count + 1, count + 2, count + 3)
	triangle(count + 1, count + 3, count + 4)
	-- A mesh of fixed size only pays for what it holds against the memory every EditableMesh on this client shares.
	local mesh = AssetService:CreateEditableMeshAsync(Content.fromObject(growing), { FixedSize = true })
	growing:Destroy()
	local points, tints = table.create(count, 0), table.create(count, 0)
	for index = 1, count do
		points[index], tints[index] = vertices[index], colorIds[index]
	end
	return {
		content = Content.fromObject(mesh),
		positions = positions,
		colors = colors,
		alphas = alphas,
		flush = function()
			local any = mesh :: any
			any:BatchSetValues(points, positions)
			any:BatchSetValues(tints, colors)
			any:BatchSetValues(tints, alphas)
		end,
	}
end

local function ramp(from: Color3, to: Color3): { Color3 }
	local steps = {}
	for index = 0, SHADES do
		steps[index + 1] = from:Lerp(to, index / SHADES)
	end
	return steps
end

local function shade(steps: { Color3 }, value: number): Color3
	return steps[(math.clamp(value, 0, 1) * SHADES + 0.5) // 1 + 1]
end

local function calmly(time: number): number
	return if GuiService.ReducedMotionEnabled then time * PortalView.CalmSpeed else time
end

-- The band's rows from inside to outside, then the second, thinner layer.
local LIP, LIP_MIDDLE, EDGE, CORE, OUTER, HALO, TIP = 0, 1, 2, 3, 4, 5, 6
local UNDER, OVER, ABOVE = 7, 8, 9

function PortalEnergy.ring(slot: Slot): Energy
	local look = if slot == "A" then PortalView.EndA else PortalView.EndB
	local flow = look.Flow
	local body = ramp(look.Deep, look.Body)
	local hot = ramp(look.Body, look.Hot)
	local mesh = newMesh(10, ANGLES, true, { 7, 3 })
	local positions, colors, alphas = mesh.positions, mesh.colors, mesh.alphas

	local angles, ovals, normals = {}, {}, {}
	for column = 1, ANGLES do
		local angle = (column - 1) / ANGLES * TAU
		local x, y = math.cos(angle) * HALF.X, math.sin(angle) * HALF.Y
		angles[column] = angle
		ovals[column] = Vector2.new(x, y)
		normals[column] = Vector2.new(x / HALF.X ^ 2, y / HALF.Y ^ 2).Unit
	end

	local function animate(now: number)
		local t = calmly(now) * flow
		for column = 1, ANGLES do
			local angle, oval, normal = angles[column], ovals[column], normals[column]
			local function put(row: number, out: number, z: number, color: Color3, alpha: number)
				local index = row * ANGLES + column
				local at = oval + normal * out
				positions[index] = Vector3.new(at.X, at.Y, z)
				colors[index], alphas[index] = color, alpha
			end
			-- Soft waves of changing thickness, about 0.2 to 0.7 studs.
			local width = 0.45 + 0.17 * sin(3 * angle - 2.3 * t) + 0.09 * sin(5 * angle + 1.4 * t)
			-- A few licks that run outwards into the pad and die.
			local lick = math.max(0, sin(4 * angle - 1.9 * t) * sin(3 * angle + 1.1 * t) - 0.45) / 0.55
			local bright = 0.5 + 0.5 * sin(2 * angle - 3.4 * t + sin(5 * angle + t))
			local z = RING_LIFT - 0.25

			put(LIP, -0.6 - 0.14 * sin(7 * angle - 3 * t), z, look.Body, 0)
			put(
				LIP_MIDDLE,
				-0.24 - 0.08 * sin(5 * angle + 2.2 * t),
				z,
				shade(hot, bright * 0.4),
				0.22 + 0.16 * bright
			)
			put(EDGE, -0.03, z, shade(body, 0.75 + 0.25 * bright), 1)
			put(CORE, width * 0.38, z + 0.01, shade(hot, 0.55 + 0.45 * bright), 1)
			put(OUTER, width, z, shade(body, 0.55 + 0.45 * bright), 0.97)
			put(HALO, width + 0.22 + 0.7 * lick, z, shade(body, 0.35 + 0.5 * lick), 0.3 + 0.55 * lick)
			put(TIP, width + 0.55 + 1.5 * lick, z, look.Deep, 0)

			-- The second layer: a thinner ribbon that runs faster and weaves over the first.
			local weave = width * 0.6 + 0.2 * sin(4 * angle - 4.1 * t) + 0.08 * sin(9 * angle - 5.3 * t)
			local strength = 0.5 + 0.5 * sin(3 * angle - 5 * t + 1.7)
			put(UNDER, weave - 0.16, z + 0.02, look.Body, 0)
			put(OVER, weave, z + 0.03, shade(hot, 0.3 + 0.6 * strength), 0.25 + 0.6 * strength)
			put(ABOVE, weave + 0.2, z + 0.02, look.Body, 0)
		end
		mesh.flush()
	end

	return { content = mesh.content, lift = RING_LIFT, animate = animate }
end

function PortalEnergy.disc(slot: Slot): Energy
	local look = if slot == "A" then PortalView.EndA else PortalView.EndB
	local flow = look.Flow
	local dark = look.Deep:Lerp(Color3.new(), 0.55)
	local low, high = ramp(dark, look.Deep), ramp(look.Deep, look.Body)
	local columns, rows = DISC_COLUMNS + 1, DISC_ROWS + 1
	local mesh = newMesh(rows, columns, false, { rows })
	local positions, colors, alphas = mesh.positions, mesh.colors, mesh.alphas

	-- A square grid folded onto the oval, so the points are spread evenly and none of them is a centre.
	for row = 0, DISC_ROWS do
		for column = 0, DISC_COLUMNS do
			local u, v = column / DISC_COLUMNS * 2 - 1, row / DISC_ROWS * 2 - 1
			local x = u * math.sqrt(1 - v * v / 2)
			local y = v * math.sqrt(1 - u * u / 2)
			local index = row * columns + column + 1
			positions[index] = Vector3.new(x * HALF.X, y * HALF.Y, DISC_LIFT - 0.3)
			alphas[index] = 1
		end
	end

	local function animate(now: number)
		local t = calmly(now)
		for index, at in positions do
			local x, y = at.X * flow, at.Y
			local bent = 0.9 * sin(0.5 * y + 0.7 * t)
			local swell = sin(0.8 * x - 0.4 * y - 1.6 * t + bent)
				+ 0.45 * sin(1.3 * x + 0.9 * y - 2.4 * t)
				+ 0.3 * sin(0.4 * x - 1.3 * y - t + bent)
			local level = math.clamp((swell + 1.5) / 3, 0, 1)
			level *= level
			colors[index] = if level < 0.4 then shade(low, level / 0.4) else shade(high, (level - 0.4) / 0.6)
		end
		mesh.flush()
	end

	return { content = mesh.content, lift = DISC_LIFT, animate = animate }
end

return PortalEnergy
