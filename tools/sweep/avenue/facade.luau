--!strict
-- The smooth fronts of the avenue: one flush plane up to run height, depth only inwards. A face is given by its frame
-- (middle of the face at height 0, z into the building) and its width.
local Shape = require("./shape")

local Facade = {}

local GLASS = { 46, 62, 84 }
local ROOM, LAMP = { 148, 112, 78 }, { 255, 214, 160 }
local DARK = { 34, 36, 44 }
local SHINE = { material = "SmoothPlastic", shine = 0.18 }
local GLOW = { material = "Neon", solid = false, shadow = false }

local function hash(n: number): number
	return (n * 7919 + 131) % 101 / 101
end

local function mix(a: { number }, b: { number }, t: number): { number }
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end

-- The wall up to run height, 28 to `top`. `kind`: "plain" (a wall to run on), "window" (a lit room behind glass),
-- "door" (a recessed way in, closed for now).
function Facade.street(
	k: any,
	f: any,
	group: string,
	w: number,
	top: number,
	tone: any,
	kind: string,
	seed: number
)
	local h = w / 2
	local base = mix(tone.wall, { 150, 148, 144 }, 0.12)
	local function box(name, x0, y0, z0, x1, y1, z1, rgb, o: any?)
		return Shape.box(k, f, group, name, x0, y0, z0, x1, y1, z1, rgb, o)
	end
	if kind == "window" and w >= 16 then
		box("wall", -h, 28, 0, -h + 3, top - 2, 3, base)
		box("wall", h - 3, 28, 0, h, top - 2, 3, base)
		box("wall", -h + 3, 28, 0, h - 3, 30.5, 3, base)
		box("wall", -h + 3, 40, 0, h - 3, top - 2, 3, base)
		Shape.glass(k, f, group, -h + 3, h - 3, 30.5, 40)
		-- The room behind: floor level with the sill, a back wall, a desk and one lamp.
		-- Behind the wall under the window, whose top is in the same plane.
		box("room floor", -h + 3, 30, 3, h - 3, 30.5, 7, DARK)
		box("room ceiling", -h + 3, 40, 3, h - 3, 40.5, 7, DARK)
		box("room wall", -h + 3, 30.5, 6.4, h - 3, 40, 7, mix(ROOM, tone.trim, hash(seed)))
		local desk = (hash(seed + 3) - 0.5) * (w - 14)
		box("room desk", desk - 3, 30.5, 3, desk + 3, 33, 5, DARK)
		local lamp = box("lamp", -w * 0.22, 39.6, 4, w * 0.22, 40, 4.5, LAMP, GLOW)
		k.light(lamp, LAMP, 18, 0.8)
	elseif kind == "door" and w >= 14 then
		box("wall", -h, 28, 0, -5, top - 2, 3, base)
		box("wall", 5, 28, 0, h, top - 2, 3, base)
		box("wall", -5, 38, 0, 5, top - 2, 3, base)
		box("door", -5, 28, 2.4, -0.1, 38, 3, DARK, SHINE)
		box("door", 0.1, 28, 2.4, 5, 38, 3, DARK, SHINE)
		local lamp = box("lamp", -2.5, 37.7, 0.8, 2.5, 38, 2, LAMP, GLOW)
		k.light(lamp, LAMP, 14, 0.9)
	else
		box("wall", -h, 28, 0, h, top - 2, 3, base)
	end
	-- A change of colour, not of depth.
	box("course", -h, top - 2, 0, h, top, 3, tone.trim)
end

-- The front above run height: piers at both edges, dark glass set back, bands by the style, a few lit rooms.
function Facade.upper(
	k: any,
	f: any,
	group: string,
	w: number,
	y0: number,
	y1: number,
	up: any,
	tone: any,
	seed: number
)
	local h = w / 2
	if y1 - y0 < 4 then
		return
	end
	local function box(name, x0, ya, z0, x1, yb, z1, rgb, o: any?)
		return Shape.box(k, f, group, name, x0, ya, z0, x1, yb, z1, rgb, o)
	end
	local style = up.style
	local pier = if style == "slab" then 2 elseif style == "frame" then 2.4 else 1.6
	box("pier", -h, y0, 0, -h + pier, y1, 3, tone.wall)
	box("pier", h - pier, y0, 0, h, y1, 3, tone.wall)
	box("glass wall", -h + pier, y0, 2.4, h - pier, y1, 3, GLASS, SHINE)
	local bays = math.max(1, math.floor((w - 2 * pier) / 9 + 0.5))
	local bay = (w - 2 * pier) / bays
	for i = 1, bays - 1 do
		local x = -h + pier + i * bay
		if style == "slab" then
			box("fin", x - 0.8, y0, 0, x + 0.8, y1 - 5, 2.4, tone.trim)
		else
			box("mullion", x - 0.3, y0, 1.4, x + 0.3, y1 - 5, 2.4, tone.trim)
		end
	end
	local every = if style == "band"
		then 14
		elseif style == "slab" then 42
		elseif style == "frame" then 28
		else 14
	local thick = if style == "band" then 5 elseif style == "frame" then 4 else 2.4
	local y = y0 + every - thick
	while y < y1 - 8 do
		-- Higher up the bands come half as often: nobody sees them closely.
		box(
			"band",
			-h + pier,
			y,
			-- A hair behind the fins, which cross it.
			0.05,
			h - pier,
			y + thick,
			2.4,
			if style == "frame" then tone.wall else tone.trim
		)
		y += if y > 150 and every < 28 then 28 else every
	end
	box("crown", -h + pier, y1 - 5, 0, h - pier, y1, 2.4, tone.wall)
	-- Lit rooms, only low down where they are seen: a warm back wall and a small lamp, set back.
	local n = 0
	local floor = y0 + 1
	while floor + 12 < math.min(y1 - 8, 120) do
		for i = 0, bays - 1 do
			local roll = hash(seed * 31 + i * 7 + math.floor(floor))
			if roll < 0.14 then
				local x0, x1 = -h + pier + i * bay + 0.5, -h + pier + (i + 1) * bay - 0.5
				local top = floor + math.min(every - thick, 11) - 0.6
				box("room wall", x0, floor, 2.2, x1, top, 2.4, mix(ROOM, { 186, 150, 104 }, roll * 6), {
					material = "SmoothPlastic",
					shadow = false,
				})
				local lamp = box("lamp", x0 + 1, top - 0.6, 1.8, x1 - 1, top - 0.3, 2.2, LAMP, GLOW)
				n += 1
				if n == 1 then
					k.light(lamp, LAMP, 14, 0.7)
				end
			end
		end
		floor += every
	end
end

return Facade
