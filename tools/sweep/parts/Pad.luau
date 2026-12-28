--!strict
-- The only way to make a portal pad on the curved city. Format of PortalPad.layout (src/shared/PortalPad.luau): one
-- thin part per flat piece, all with one parent, face flush with the wall. The tag PortalWall lets portals take on it
-- and puts the liquid sheet on it (src/client/Effects/PortalSheets).
local r = require("@lune/roblox")

local V, CF = r.Vector3, r.CFrame
local PINK = { 196, 104, 168 }
local WALL = { 72, 74, 82 }
local PROUD = 0.1 -- the face stands this far out of the wall's plane
local THICK = 0.2
local BACK = 3

local Pad = {}

-- `pad`: an entry of Layout.pads(). Returns the pieces, left to right as seen from the front.
function Pad.build(k: any, pad: any): { any }
	local parent = k.I.new("Model")
	parent.Name = pad.id
	parent.Parent = k.unit
	local up = V.new(0, 1, 0)
	local pieces = {}
	for i = 1, #pad.points - 1 do
		local a, b = pad.points[i], pad.points[i + 1]
		local from, to = V.new(a[1], pad.y, a[2]), V.new(b[1], pad.y, b[2])
		local width = (to - from).Magnitude
		local right = (to - from).Unit
		local front = right:Cross(up).Unit
		local middle = (from + to) / 2 + up * pad.high / 2
		local face = CF.fromMatrix(middle + front * (PROUD - THICK / 2), right, up, front)
		local part = k.part(
			"pads",
			`{pad.id} piece {i}`,
			{ width, pad.high, THICK },
			face,
			PINK,
			{ material = "SmoothPlastic" }
		)
		part.Parent = parent
		part:AddTag("PortalSurface")
		part:AddTag("PortalWall")
		for name, value in
			{
				Pad = pad.id,
				Piece = i,
				Width = width,
				Height = pad.high,
				Front = front,
				Pair = pad.pair,
				Moving = false,
				ClearDepth = 0, -- measured by the bake
				Level = if pad.y >= 26 then "upper" else "under",
			}
		do
			part:SetAttribute(name, value)
		end
		table.insert(pieces, part)
		-- Solid wall behind the whole face. A hair behind the wall's plane, so that it never flickers with a front.
		local back = CF.fromMatrix(middle - front * (PROUD + BACK / 2), right, up, front)
		local wall = k.part("pads", "pad wall", { width, pad.high, BACK }, back, WALL)
		wall:SetAttribute("Strength", "unbreakable")
		wall.Parent = parent
	end
	return pieces
end

return Pad
