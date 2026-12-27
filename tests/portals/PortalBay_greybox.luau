--!strict
-- An example portal spot, showing the world lane how one is built. Every size is in studs.
--
-- The rules it follows:
--   * The panel a portal lands on is flat, upright, at least 9 by 11, and tagged "PortalWall".
--   * Around it the wall steps OUT towards the player in thin layers, so the energy sits at the back of a recess.
--   * Nothing covers the oval opening, 6.5 by 9, and nothing stands in the 4 studs in front of it.
--   * The sill is level with the floor outside, so nobody trips on the way in.
--   * The light line is a dim cool white, so the portal stays the brightest thing. Violet comes only from the portal itself.

local CollectionService = game:GetService("CollectionService")

local PANEL = Vector2.new(9, 11)
-- Each layer: how much wider the hole is than the last one on each side, and how far the layer stands out.
local LAYERS = { { 0, 0.5 }, { 0.5, 0.5 }, { 0.5, 0.6 }, { 0.75, 0.6 } }
local LINE = Color3.fromRGB(105, 125, 135)
local TRIM = Color3.fromRGB(92, 98, 108)

-- `foot` is on the building's face at floor level, looking out. The bay stands in front of the face.
return function(foot: CFrame, color: Color3): Model
	local bay = Instance.new("Model")
	bay.Name = "PortalBay_greybox"

	local function block(
		name: string,
		size: Vector3,
		at: CFrame,
		blockColor: Color3,
		material: Enum.Material
	): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.CFrame = foot * at
		part.Color = blockColor
		part.Material = material
		part.Parent = bay
		return part
	end

	local panel = block(
		"Panel",
		Vector3.new(PANEL.X, PANEL.Y, 0.5),
		CFrame.new(0, PANEL.Y / 2, -0.25),
		Color3.fromRGB(22, 24, 30),
		Enum.Material.Metal
	)
	CollectionService:AddTag(panel, "PortalWall")

	local half, top, front = PANEL.X / 2, PANEL.Y, 0.5
	for index, layer in LAYERS do
		half += layer[1]
		top += layer[1]
		local depth = layer[2]
		local width = 1.1 + index * 0.25
		local shade = if index % 2 == 0 then TRIM else color:Lerp(Color3.new(), 0.35)
		local z = -front - depth / 2
		for side = -1, 1, 2 do
			block(
				"Jamb",
				Vector3.new(width, top + width, depth),
				CFrame.new(side * (half + width / 2), (top + width) / 2, z),
				shade,
				Enum.Material.Metal
			)
			for bolt = 1, 4 do
				block(
					"Bolt",
					Vector3.new(0.22, 0.22, 0.14),
					CFrame.new(side * (half + width - 0.3), bolt * 2.2 - 0.6, -front - depth),
					TRIM:Lerp(Color3.new(), 0.3),
					Enum.Material.Metal
				)
			end
		end
		block(
			"Lintel",
			Vector3.new(half * 2, width, depth),
			CFrame.new(0, top + width / 2, z),
			shade,
			Enum.Material.Metal
		)
		if index == 2 then -- the light line hides in the corner behind the next layer
			for side = -1, 1, 2 do
				block(
					"Line",
					Vector3.new(0.12, top, 0.12),
					CFrame.new(side * (half + 0.44), top / 2, -front - depth - 0.06),
					LINE,
					Enum.Material.Neon
				)
			end
			block(
				"Line",
				Vector3.new(half * 2 + 1, 0.12, 0.12),
				CFrame.new(0, top + 0.44, -front - depth - 0.06),
				LINE,
				Enum.Material.Neon
			)
		end
		front += depth
	end
	-- A wide canopy and two stepped feet break up the outline.
	block(
		"Canopy",
		Vector3.new(half * 2 + 6, 0.8, front + 1.2),
		CFrame.new(0, top + 2.6, -(front + 1.2) / 2),
		color:Lerp(Color3.new(), 0.5),
		Enum.Material.Metal
	)
	for side = -1, 1, 2 do
		block(
			"Foot",
			Vector3.new(2.4, 1.4, front + 0.8),
			CFrame.new(side * (half + 1.6), 0.7, -(front + 0.8) / 2),
			TRIM,
			Enum.Material.Metal
		)
		block(
			"Foot",
			Vector3.new(1.6, 0.7, front + 1.6),
			CFrame.new(side * (half + 1.6), 0.35, -(front + 1.6) / 2),
			color:Lerp(Color3.new(), 0.5),
			Enum.Material.Metal
		)
	end
	return bay
end
