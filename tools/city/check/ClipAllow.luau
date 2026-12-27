--!strict
-- The rules by kind of part, and the reviewed exceptions of `lune run clip-check`. One line each, with why.
local Allow = {}

-- Parts that are things put into the world, by words in their name. Everything else is structure.
Allow.props = {
	{ kind = "person", words = { "^torso$", "^thigh", "^shin", "^arm [LR]", "^fore " } },
	{ kind = "seat", words = { "bench", "stool", "chair", "table" } },
	{ kind = "stand", words = { "crate", "barrel", "bin$", "stall", "cart", "vending", "bollard", "kiosk" } },
	{ kind = "hung", words = { "sign", "blade", "awning", "lamp", "lantern", "screen", "banner", "flag" } },
}

-- Overlaps that are meant: true lets the pair pass.
function Allow.joint(kind: string, p: any, q: any, other: string?): boolean
	-- One thing is made of several parts of one group.
	if other == kind and (kind == "person" or p.unit == q.unit) then
		return true
	end
	-- A shop sign's mount sits behind the board, against the fascia it is screwed to.
	if p.name == "sign bracket" and q.name == "fascia" then
		return true
	end
	-- Leaves, water and light are soft.
	return q.name == "leaves"
		or q.name == "leaf"
		or string.find(q.name, "water") ~= nil
		or string.find(q.name, "glow") ~= nil
end

-- Things that hang in the air on purpose.
local FLOATING = {
	"^Hologram/",
	"Far/",
	"beam",
	"drop",
	"drip",
	"smoke",
	"steam",
	"rain",
	"bird",
	"cloud",
	"sky car",
	"ripple",
	"glint",
	"route dash",
	"Labels",
}
function Allow.floats(p: any): boolean
	local text = p.unit .. "/" .. p.name
	for _, word in FLOATING do
		if string.find(text, word) then
			return true
		end
	end
	return false
end

-- Openings in a deck that are meant: boxes {x0, z0, x1, z1, level}.
local OPENINGS: { { number } } = {}
function Allow.gap(x: number, level: number, z: number): boolean
	-- The glass roof of the centre is meant to have open seams between panes, steel and collar.
	if level == 36 and x * x + z * z < 44 * 44 then
		return true
	end
	for _, o in OPENINGS do
		if level == o[5] and x >= o[1] and x <= o[3] and z >= o[2] and z <= o[4] then
			return true
		end
	end
	return false
end

-- Open edges that are meant, by the part that ends there and its level. A fall to the kill height is never one.
local EDGES: { [string]: number } = {
	["gallery edge"] = -8, -- the gallery looks down into the plaza
	["street edge"] = 0, -- the old streets end in a ledge above the gallery
	["gallery stairs side"] = 0, -- 3 studs of stair flank on the same ledge
	["rim"] = 28, -- the opening round the inner ring (docs/MAP.md)
	["ring outside"] = 36, -- the ring stands free in that opening
	["court"] = 28, -- courts A and C are open to the street below
	["coping"] = 40, -- raised terraces: a jump down to the street
	["terrace end"] = 40,
	["terrace wall"] = 40, -- 3 studs of wall end on the same terraces
	["frame"] = -8, -- the top of the lower gate frame on the column, a ledge and not a floor
}
function Allow.hole(name: string, level: number, deadly: boolean): boolean
	return not deadly and EDGES[name] == level
end

-- What goes into its own housing, or ends at the ground: moving part = what it may enter.
local SWEEPS = {
	["shutter"] = "hatch box", -- a shutter rolls up into its box
	["belt goods"] = "belt mouth", -- goods on a belt go into the opening at its end
	["drip"] = "road", -- a drop lands
	["ripple"] = "base", -- a ring of water spreads under the rim of its basin
}
function Allow.sweep(q: any, root: string): boolean
	local moving = string.match(root, "[^/]*$") :: string
	if SWEEPS[moving] == q.name then
		return true
	end
	return q.name == "leaves" or string.find(q.name, "water") ~= nil
end

return Allow
