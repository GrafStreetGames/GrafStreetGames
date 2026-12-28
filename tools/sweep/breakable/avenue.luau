--!strict
-- The avenue's enterable buildings (S4, V2, V1, S3): stretches of the ground floor's street walls break. Their piers
-- and floor bands are the frame and stay; so do run walls, pads, stairs, lifts and the headquarters' own lobby front.
-- Stretches picked one at a time with the sight line check (sweep-check).
local r = require("@lune/roblox")

local Adopt = require("./adopt")
local Frame = require("../frame")
local Shape = require("../avenue/shape")

local CF = r.CFrame

local Avenue = {}

local HIGH = 12 -- up to the floor band (tools/sweep/avenue/lots.luau, `shell`)
local PIER = 1.5

-- By lot without its "t": which faces. `side`, `i` as Shape.faces names them; `part` of a face split in three.
type Pick = { side: string, i: number, at: { { number } }, part: number?, post: number? }
-- A third of S4's long side, between its piers. In the corner thirds the end face's pier stands in at the outer end.
local FIRST, LAST = { { -11, 0 }, { 0, 12.5 } }, { { -12.5, 0 }, { 0, 11 } }
local SHORT = { { 0, 11 } } -- the foot bridge's girder lands on the other half
local PICKS: { [string]: { Pick } } = {
	S4 = {
		{ side = "in", i = 1, part = 1, at = FIRST },
		{ side = "in", i = 1, part = 3, at = SHORT },
		{ side = "out", i = 1, part = 1, at = FIRST },
		{ side = "out", i = 1, part = 3, at = LAST },
	},
	-- The hall's stairs run along its ends, 2.5 in from the face: thinner posts there.
	V2 = {
		-- (End 0 broken gave a view of 383 along the outer streets.)
		{ side = "end", i = 1, at = { { -24, -10 }, { 10, 24 } }, post = 0.5 },
	},
	V1 = {
		{ side = "end", i = 0, at = { { -9, 5 }, { 9, 23 } } },
		{ side = "end", i = 1, at = { { -23, -9 }, { -5, 9 } } },
	},
	S3 = {
		-- (End 0 carries the pad P5.)
		-- (At each corner the end face's pier stands in.)
		{ side = "out", i = 1, at = { { -15.5, -5 }, { -5, 8 } } },
		{ side = "out", i = 4, at = { { -8, 5 }, { 5, 15.5 } } },
		{ side = "end", i = 1, at = { { -23, -9 }, { 9, 23 } } },
	},
}

local function half(n: number): number
	return math.round(n * 2) / 2
end

-- The frame of a face, or of one of the parts a wide face is built in (lots.luau, `split`).
local function frameOf(face: any, part: number?): any
	if not part then
		return face.f
	end
	local n = math.ceil(face.w / 34)
	return face.f * CF.new(-face.w / 2 + (part - 0.5) * face.w / n, 0, 0)
end

function Avenue.join(k: any, model: any, lot: any)
	local base = lot.id:gsub("t$", "")
	local list = PICKS[base]
	if not list then
		return
	end
	local group = `{lot.id}{if base == "V1" or base == "V2" then "" else "_greybox"}/1`
	local faces = Shape.faces(lot)
	for n, pick in list do
		local face: any = nil
		for _, one in faces do
			if one.side == pick.side and one.i == pick.i then
				face = one
			end
		end
		assert(face, `{lot.id}: no face {pick.side} {pick.i}`)
		local cells = {}
		for _, at in pick.at do
			table.insert(cells, { x0 = at[1], x1 = at[2], storey = 1, high = HIGH, post = pick.post })
		end
		Adopt.face(k, model, `{lot.id}/{pick.side}{n}`, frameOf(face, pick.part), group, cells)
	end
end

return Avenue
