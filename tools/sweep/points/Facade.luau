--!strict
-- Team c's shared pieces: the flush plinth of a closed front, the calm towers above it, tube letters. A "face" is a
-- frame (origin at the middle of the face at height 0, z into the building, see ../frame.luau) and a width.
local r = require("@lune/roblox")

local Draw = require("../parts/SketchDraw")
local Frame = require("../frame")

local V, CF = r.Vector3, r.CFrame

local Facade = {}

export type Rgb = { number }

Facade.TONES = Draw.TONES
Facade.WARM = { 255, 214, 150 } :: Rgb
Facade.LETTER = { 255, 204, 96 } :: Rgb
Facade.GLASS = { 86, 118, 136 } :: Rgb
local DARK: Rgb = { 22, 24, 30 }
local ROOM: { Rgb } = { { 150, 112, 76 }, { 132, 124, 112 }, { 146, 96, 70 } }

local SignUnit = require("../../city/parts/SignUnit")

local NEON = { material = "Neon", solid = false, shadow = false }

-- Flush wall up to here: 18 above the street, the height one runs and jumps along.
Facade.SHOULDER = 46

local function put(k: any, face: any, group: string): any
	local build = Frame.put(k, face, group)
	return function(name, x0, y0, z0, x1, y1, z1, rgb: Rgb, options: any?, strength: string?): any
		if x1 - x0 < 0.05 or y1 - y0 < 0.05 or z1 - z0 < 0.05 then
			return nil
		end
		local part = build(name, x0, y0, z0, x1, y1, z1, rgb, options)
		part:SetAttribute("Strength", strength or "unbreakable")
		return part
	end
end
Facade.put = put

-- A thin tube of light, always with a job: a door, a letter, an edge.
function Facade.tube(k: any, face: any, group: string, x0, y0, x1, y1, z: number, rgb: Rgb)
	put(k, face, group)("light", x0, y0, z - 0.12, x1, y1, z + 0.12, rgb, NEON)
end

local CORE: Rgb = { 236, 244, 255 }

-- A thin tube with a pale core, between two corners in the face's plane. `z` is the face it lies on.
function Facade.neon(k: any, face: any, group: string, x0, y0, x1, y1, z: number, rgb: Rgb)
	local build = put(k, face, group)
	build("light", x0, y0, z - 0.12, x1, y1, z, rgb, NEON)
	-- The core: a third as thick, along the tube's middle, just proud of it.
	local cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
	local w, h = x1 - x0, y1 - y0
	if w > h then
		build("light core", x0, cy - 0.035, z - 0.15, x1, cy + 0.035, z - 0.12, CORE, NEON)
	else
		build("light core", cx - 0.035, y0, z - 0.15, cx + 0.035, y1, z - 0.12, CORE, NEON)
	end
end

-- Letters on a 3 by 5 grid, square strokes: each entry is x0, y0, x1, y1 in grid points, x to the reader's right.
local LETTERS: { [string]: { { number } } } = {
	A = { { 0, 0, 0, 4 }, { 2, 0, 2, 4 }, { 0, 4, 2, 4 }, { 0, 2, 2, 2 } },
	B = {
		{ 0, 0, 0, 4 },
		{ 0, 0, 2, 0 },
		{ 0, 4, 1, 4 },
		{ 0, 2, 1, 2 },
		{ 1, 4, 2, 3 },
		{ 1, 2, 2, 3 },
		{ 2, 1, 2, 0 },
		{ 1, 2, 2, 1 },
	},
	C = { { 0, 0, 0, 4 }, { 0, 0, 2, 0 }, { 0, 4, 2, 4 } },
	D = { { 0, 0, 0, 4 }, { 0, 0, 1, 0 }, { 0, 4, 1, 4 }, { 1, 4, 2, 3 }, { 2, 1, 2, 3 }, { 1, 0, 2, 1 } },
	E = { { 0, 0, 0, 4 }, { 0, 0, 2, 0 }, { 0, 4, 2, 4 }, { 0, 2, 2, 2 } },
}

-- A letter on a dark board, `size` high, its middle at (x, y). The board's face stands at `z`.
local function drawLetter(
	k: any,
	face: any,
	group: string,
	letter: string,
	x,
	y,
	size: number,
	z: number,
	rgb: Rgb?
)
	local lit = rgb or Facade.LETTER
	local build = put(k, face, group)
	local unit = size / 6
	local half = size / 2
	build("sign board", x - half * 0.8, y - half, z, x + half * 0.8, y + half, z + 0.6, DARK)
	local thick = math.max(0.22, size * 0.035)
	for _, s in LETTERS[letter] do
		-- +x of the frame is the reader's left.
		local ax, ay = x - (s[1] - 1) * unit, y + (s[2] - 2) * unit
		local bx, by = x - (s[3] - 1) * unit, y + (s[4] - 2) * unit
		if s[1] ~= s[3] and s[2] ~= s[4] then
			-- A cut corner.
			local long = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
			local at = CF.new((ax + bx) / 2, (ay + by) / 2, z - 0.15)
				* CF.Angles(0, 0, math.atan2(by - ay, bx - ax))
			local part = Frame.part(k, group, "light", V.new(long, thick, thick), face * at, lit, NEON, face)
			part:SetAttribute("Strength", "unbreakable")
		else
			Facade.tube(
				k,
				face,
				group,
				math.min(ax, bx) - thick / 2,
				math.min(ay, by) - thick / 2,
				math.max(ax, bx) + thick / 2,
				math.max(ay, by) + thick / 2,
				z - 0.15,
				lit
			)
		end
	end
end

function Facade.letter(
	k: any,
	face: any,
	group: string,
	letter: string,
	x,
	y,
	size: number,
	z: number,
	rgb: Rgb?
)
	SignUnit.draw(k, "letter", function()
		drawLetter(k, face, group, letter, x, y, size, z, rgb)
	end)
end

-- A shallow real room in a recess 2 deep: its back wall, a small lamp under the head, one shape, glass in front.
local function room(k: any, face: any, group: string, x0, x1, y0, y1, seed: number)
	local build = put(k, face, group)
	local none = { material = "SmoothPlastic", solid = false, shadow = false }
	build("room back", x0, y0, 1.8, x1, y1, 2, ROOM[seed % #ROOM + 1], none)
	local at = x0 + (x1 - x0) * (0.15 + seed % 4 * 0.15)
	build("room shape", at, y0, 1.2, at + (x1 - x0) * 0.22, y0 + 3 + seed % 3, 1.8, DARK, none)
	local mid = (x0 + x1) / 2
	build("lamp", mid - 2, y1 - 0.3, 0.8, mid + 2, y1, 1.2, Facade.WARM, NEON)
	build("room glass", x0, y0, 0.25, x1, y1, 0.45, Facade.GLASS, { material = "Glass", clear = 0.75 })
end

-- The front of a closed building from the street to the shoulder, 2 deep: flush piers and head, deep bays between.
-- The body stands behind it, at z = 2.
function Facade.plinth(k: any, face: any, group: string, wide: number, tone: string, seed: number)
	local t = Facade.TONES[tone]
	local build = put(k, face, group)
	local n = math.max(1, math.floor(wide / 30 + 0.5))
	local pier = 5
	local bay = (wide - pier) / n - pier
	for i = 0, n do
		local x = -wide / 2 + i * (bay + pier)
		build("pier", x, 28, 0, x + pier, Facade.SHOULDER, 2, t.wall)
	end
	for i = 0, n - 1 do
		local x0 = -wide / 2 + pier + i * (bay + pier)
		local x1 = x0 + bay
		build("head", x0, 41, 0, x1, Facade.SHOULDER, 2, t.trim)
		build("foot", x0, 28, 0, x1, 29.2, 2, DARK)
		if (seed * 7 + i * 3) % 5 < 2 then
			room(k, face, group, x0, x1, 29.2, 41, seed + i)
		end
	end
end

-- One tier of a tower: a dark core set back 1.5, flush piers on every face that make deep slots, and a cap.
-- `faces`: { frame, width } of the tier's outer faces at height 0.
function Facade.tier(
	k: any,
	group: string,
	faces: { { any } },
	y0: number,
	y1: number,
	tone: string,
	seed: number,
	pitch: number?
)
	local t = Facade.TONES[tone]
	for f, item in faces do
		local face, wide = item[1], item[2]
		local build = put(k, face, group)
		local n = math.max(1, math.floor(wide / (pitch or 18) + 0.5))
		local pier = math.min(11, wide / (n + 1) * 0.6)
		local slot = (wide - pier * (n + 1)) / n
		for i = 0, n do
			local x = -wide / 2 + i * (pier + slot)
			build("pier", x, y0, 0, x + pier, y1 - 4, 1.5, t.wall)
		end
		build("cap", -wide / 2, y1 - 4, 0, wide / 2, y1, 1.5, t.trim)
		-- A few lit floors in the slots: a warm strip of ceiling and the wall under it.
		for i = 0, n - 1 do
			local q = (seed * 13 + f * 7 + i * 5) % 11
			if q < 3 then
				local x = -wide / 2 + pier + i * (pier + slot)
				local y = y0
					+ 8
					+ ((seed * 31 + f * 17 + i * 23) % math.max(1, math.floor((y1 - y0 - 30) / 10))) * 10
				if y + 8 < y1 - 6 then
					local none = { material = "SmoothPlastic", solid = false, shadow = false }
					build("room wall", x + 0.2, y, 1.35, x + slot - 0.2, y + 6, 1.5, ROOM[q + 1], none)
					build("lamp", x + slot * 0.2, y + 5.5, 1, x + slot * 0.8, y + 5.9, 1.3, Facade.WARM, NEON)
				end
			end
		end
	end
end

-- The four faces of a box standing in `mid` (its centre at height 0), w wide and l deep.
function Facade.faces(mid: any, w: number, l: number): { { any } }
	return {
		{ mid * CF.new(0, 0, -l / 2), w },
		{ mid * CF.new(0, 0, l / 2) * CF.Angles(0, math.pi, 0), w },
		{ mid * CF.new(-w / 2, 0, 0) * CF.Angles(0, math.pi / 2, 0), l - 3 },
		{ mid * CF.new(w / 2, 0, 0) * CF.Angles(0, -math.pi / 2, 0), l - 3 },
	}
end

-- A tower over a straight footprint: two or three big steps by its style.
function Facade.tower(
	k: any,
	group: string,
	mid: any,
	w: number,
	l: number,
	foot: number,
	up: any,
	seed: number
)
	local t = Facade.TONES[up.tone]
	local high = up.top - foot
	local steps: { { number } } -- share of the height, inset
	if high < 70 then
		steps = { { 1, 0 } }
	elseif up.style == "step" then
		steps = { { 0.45, 0 }, { 0.75, 10 }, { 1, 17 } }
	elseif up.style == "slab" then
		steps = { { 0.18, 0 }, { 1, 9 } }
	elseif up.style == "frame" then
		steps = { { 0.6, 2 }, { 1, 6 } }
	else
		steps = { { 0.82, 0 }, { 1, 7 } }
	end
	local y = foot
	for i, step in steps do
		local top = foot + high * step[1]
		local inset = math.min(step[2], w / 2 - 12, l / 2 - 12)
		local wi, li = w - 2 * inset, l - 2 * inset
		local build = put(k, mid, group)
		build("core", -wi / 2 + 1.5, y, -li / 2 + 1.5, wi / 2 - 1.5, top - 0.1, li / 2 - 1.5, t.deep)
		Facade.tier(
			k,
			group,
			Facade.faces(mid, wi, li),
			y,
			top,
			up.tone,
			seed + i,
			if up.style == "slab" then 26 else 18
		)
		build("roof", -wi / 2, top, -li / 2, wi / 2, top + 1.5, li / 2, t.wall)
		y = top + 1.5
	end
end

return Facade
