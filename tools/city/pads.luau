-- Builds portal pads for the city generator: flat on a wall, or bent along its front. See docs/MAP.md.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

-- The game's own module, so the generator and the game can't disagree about a pad's form.
local PortalPad = luau.load(fs.readFile("src/shared/PortalPad.luau"), {
	debugName = "PortalPad",
	injectGlobals = true,
	environment = { Vector3 = roblox.Vector3, CFrame = roblox.CFrame },
})()

local Pads = {}

-- `points` are the bottom corners of the face at its ends and joints, from left to right as seen from the front.
-- `up` runs up the surface and defaults to straight up. Returns the parts to make (see PortalPad.layout).
Pads.layout = PortalPad.layout

-- Makes the parts of one pad in `folder` of the kit. `name` is unique in that folder; `extra` are attributes every
-- piece gets (Pair, Facing and so on).
function Pads.build(
	k,
	folder: string,
	name: string,
	points: { any },
	height: number,
	up: any?,
	extra: { [string]: any }?
)
	local parts = {}
	for _, blank in PortalPad.layout(points, height, up) do
		local size = { blank.size.X, blank.size.Y, blank.size.Z }
		local part = k.part(
			folder,
			`{name} piece {blank.index}`,
			size,
			blank.cframe,
			{ 126, 142, 152 },
			{ material = "SmoothPlastic", shadow = false }
		)
		part:AddTag("PortalSurface")
		part:AddTag("PortalWall")
		part:SetAttribute("Pad", name)
		part:SetAttribute("Piece", blank.index)
		part:SetAttribute("Width", blank.width)
		part:SetAttribute("Height", blank.height)
		part:SetAttribute("Front", blank.front)
		part:SetAttribute("Moving", false)
		for key, value in extra or {} do
			part:SetAttribute(key, value)
		end
		table.insert(parts, part)
	end
	return parts
end

return Pads
