--!strict
-- The rules by kind of part, and the reviewed exceptions of `lune run clip-check`. One line each, with why.
local Allow = {}

-- Parts that are things put into the world, by words in their name. Everything else is structure.
Allow.props = {
	{ kind = "person", words = { "^torso$", "^head$", "^thigh", "^shin", "^arm [LR]", "^fore " } },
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
	for _, o in OPENINGS do
		if level == o[5] and x >= o[1] and x <= o[3] and z >= o[2] and z <= o[4] then
			return true
		end
	end
	return false
end

-- Moving parts that may pass into what holds them.
function Allow.sweep(_p: any, q: any): boolean
	return q.name == "leaves" or string.find(q.name, "water") ~= nil
end

return Allow
