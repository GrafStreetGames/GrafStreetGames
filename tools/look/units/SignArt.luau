--!strict
-- Pixel pictures for screens, posters and projections. All are our own drawings.
-- A picture is a grid: at(x, y) gives a colour name, y counts up. `panes` turns it into few rectangles.
local Types = require("../types")
local merge = require("../merge")

type Rgb = Types.Rgb
export type Ink = { colour: Rgb, alpha: number? }
export type Picture = {
	wide: number,
	high: number,
	base: string,
	inks: { [string]: Ink },
	at: (number, number) -> string?,
}

local Art = {}

local function ink(r: number, g: number, b: number, alpha: number?): Ink
	return { colour = { r, g, b }, alpha = alpha }
end

local function ordered(x: number, y: number): number
	-- 2 x 2 ordered dither, 0 to 0.75
	return ((x % 2) * 2 + (y % 2) * 3) % 4 / 4
end

-- The first pane fills the whole picture with its most common ink, so no seams show between the others.
function Art.panes(into: { Types.Pane }, picture: Picture, u: number, v: number, pixel: number)
	local base = picture.base
	local ground = picture.inks[base]
	table.insert(into, {
		u = u,
		v = v,
		w = picture.wide * pixel,
		h = picture.high * pixel,
		colour = ground.colour,
		alpha = ground.alpha,
	})
	local pieces = merge(picture.wide, picture.high, 1, function(x, y)
		local key = picture.at(x, y)
		return if key == base then nil else key
	end)
	for _, piece in pieces do
		local paint = picture.inks[piece.key]
		table.insert(into, {
			u = u + piece.x * pixel,
			v = v + piece.y * pixel,
			w = piece.sx * pixel,
			h = piece.sy * pixel,
			colour = paint.colour,
			alpha = paint.alpha,
		})
	end
end

-- Rose mural: a snail that carries a lit tower block as its shell past a dark roofline.
function Art.snail(wide: number, high: number): Picture
	local shellX, shellY, radius = wide * 0.4, high * 0.54, high * 0.31
	local foot = math.floor(high * 0.2)
	local neckX = math.floor(wide * 0.76)
	return {
		wide = wide,
		high = high,
		base = "sky",
		inks = {
			sky = ink(150, 34, 58),
			glow = ink(196, 52, 70),
			shell = ink(92, 20, 46),
			coil = ink(255, 122, 108),
			lit = ink(255, 206, 128),
			body = ink(255, 178, 150),
			shade = ink(222, 96, 92),
			roof = ink(40, 14, 32),
			spark = ink(255, 150, 80),
			far = ink(116, 24, 50),
		},
		at = function(x: number, y: number): string?
			local roof = math.floor(
				foot - 3 + 2.2 * math.sin(math.floor(x / 5) * 2.3) + 1.2 * math.sin(math.floor(x / 3))
			)
			if y < roof then
				return if x % 5 == 2 and y % 3 == 1 and (x * 3 + y) % 7 < 3 then "spark" else "roof"
			end
			local dx, dy = x + 0.5 - shellX, y + 0.5 - shellY
			local far = math.sqrt(dx * dx + dy * dy)
			if far < radius then
				-- One spiral line, windows between its turns.
				local turn = (math.atan2(dy, dx) / (2 * math.pi) + far / (radius * 0.36)) % 1
				if turn < 0.24 or far > radius - 1 then
					return "coil"
				end
				return if x % 3 == 0 and y % 3 == 1 and (x * 5 + y * 7) % 11 < 7 then "lit" else "shell"
			end
			local left = shellX - radius * 1.3
			local neck = math.floor((x - neckX) * 0.3)
			if y < foot + 3 and x > left and x < neckX + 4 then
				return if y < foot then "shade" else "body"
			end
			if x >= neckX - 2 + neck * 0 and x < neckX + 5 and y < high * 0.52 then
				return if x < neckX then "shade" else "body"
			end
			if y >= foot + 3 and y < foot + 7 and x > neckX - 8 + (y - foot) and x < neckX then
				return "shade"
			end
			for index, lean in { -1, 1 } do
				local up = y - math.floor(high * 0.52)
				local stalk = neckX + (if index == 1 then 0 else 4) + math.floor(up / 3) * lean
				if up >= 0 and up < 7 + index and x == stalk then
					return "body"
				end
				if up >= 7 + index and up < 9 + index and math.abs(x - stalk) < 1.5 then
					return "lit"
				end
			end
			local block = (math.floor(x / 6) * 7) % 5
			if y < high * 0.3 + block * 2 and math.floor(x / 6) % 3 ~= 1 then
				return if x % 6 == 2 and y % 4 == 1 then "glow" else "far"
			end
			return if far < radius * 1.9 and far / radius - 1 < 0.15 + ordered(x, y) * 0.9
				then "glow"
				else "sky"
		end,
	}
end

-- Blue poster: a pale umbrella in slanting rain above still water.
function Art.umbrella(wide: number, high: number): Picture
	local middle, base = math.floor(wide / 2), math.floor(high * 0.5)
	local radius = math.floor(wide * 0.36)
	return {
		wide = wide,
		high = high,
		base = "deep",
		inks = {
			deep = ink(24, 52, 132),
			mid = ink(34, 82, 184),
			pale = ink(196, 226, 246),
			shade = ink(92, 156, 222),
			rain = ink(72, 142, 232),
			water = ink(18, 38, 104),
			crest = ink(66, 196, 226),
		},
		at = function(x: number, y: number): string?
			local dx, dy = x - middle, y - base
			local dome = radius * radius - dx * dx
			if dy >= 0 and dome > 0 and dy < math.sqrt(dome) * 0.82 then
				-- Scalloped lower edge and darker ribs.
				if dy == 0 and math.abs(dx) % 6 == 3 then
					return "deep"
				end
				return if math.abs(dx) % 6 == 0 and dy < radius * 0.5 or dx < -radius * 0.55
					then "shade"
					else "pale"
			end
			if
				dx == 0 and dy < 0 and dy > -radius
				or (dy == -radius and dx >= 0 and dx < 4)
				or (dx == 3 and dy == 1 - radius)
			then
				return "pale"
			end
			local shore = math.floor(high * 0.2)
			if y < shore then
				return if y % 3 == 1 and (x + y * 5) % 13 < 6 then "crest" else "water"
			end
			if math.abs(dx) >= radius * 0.9 or dy > radius then
				if (x + math.floor(y / 2)) % 7 == 0 and (y + x * 3) % 11 < 6 then
					return "rain"
				end
			end
			return if y / high + ordered(x, y) * 0.3 > 0.78 then "mid" else "deep"
		end,
	}
end

-- One-colour projection: a big carp seen from the side over three rolling waves, on a thin sheet of light.
function Art.carp(wide: number, high: number): Picture
	local long = wide * 0.84
	local tail = wide * 0.07
	return {
		wide = wide,
		high = high,
		base = "sheet",
		inks = {
			sheet = ink(168, 26, 40, 0.36),
			line = ink(222, 52, 58, 0.36),
			body = ink(255, 98, 78),
			scale = ink(214, 58, 56),
			pale = ink(255, 228, 208),
			fin = ink(255, 142, 118, 0.12),
			eye = ink(48, 8, 20),
			wave = ink(255, 110, 104, 0.12),
		},
		at = function(x: number, y: number): string?
			local t = (x + 0.5 - tail) / long -- 0 at the tail tips, 1 at the mouth
			local middle = high * 0.6 + high * 0.045 * math.sin(t * 4.4 + 0.4)
			local up = y + 0.5 - middle
			if t >= 0 and t <= 1 then
				if t < 0.24 then
					-- Forked tail: two lobes with ribs.
					local spread = (0.24 - t) / 0.24
					local outer, inner = high * (0.03 + 0.15 * spread ^ 0.9), high * 0.1 * spread ^ 1.5
					if math.abs(up) <= outer and math.abs(up) >= inner then
						return if (x + math.floor(math.abs(up) * 0.7)) % 3 == 0 then "scale" else "fin"
					end
				else
					local s = (t - 0.24) / 0.76
					local arch = math.sin(math.min(1, s ^ 0.8) * math.pi * 0.93 + 0.14)
					local back, belly = high * 0.135 * arch, -high * 0.115 * arch
					if up <= back and up >= belly then
						if s > 0.86 and s < 0.9 and math.abs(up - high * 0.022) < 1.1 then
							return "eye"
						end
						if math.abs(s - 0.77 + 0.03 * (up / back) ^ 2) < 0.012 then
							return "scale"
						end
						local saddle = (s > 0.77)
							or (up > back * 0.1 and (math.abs(s - 0.55) < 0.09 or math.abs(s - 0.24) < 0.07))
						if saddle or up < belly * 0.72 then
							return "pale"
						end
						return if x % 4 == (if y % 4 < 2 then 0 else 2) and y % 2 == 0
							then "scale"
							else "body"
					end
					-- Back fin with a ragged edge, two belly fins, one breast fin.
					local crest = if s > 0.3 and s < 0.68
						then high * 0.085 * ((s - 0.22) / 0.46) + (x % 3) * 0.7
						else 0
					if up > back and up < back + crest then
						return if x % 3 == 0 then "scale" else "fin"
					end
					for _, root in { 0.68, 0.32 } do
						local sweep = (root - s) / 0.15
						if sweep > 0 and sweep < 1 and up < belly and up > belly - high * 0.085 * sweep then
							return if x % 3 == 0 then "scale" else "fin"
						end
					end
				end
			end
			for index = 1, 3 do
				local crest = math.floor(high * 0.075 * index + 2.4 * math.sin(x * 0.3 + index * 1.9))
				if y == crest and (x + index * 7) % 17 < 13 then
					return "wave"
				end
			end
			return if y % 4 == 0 then "line" else "sheet"
		end,
	}
end

-- Amber advert: a dark kettle with a curl of steam on a warm field.
function Art.kettle(wide: number, high: number): Picture
	local cx, base = math.floor(wide * 0.46), math.floor(high * 0.2)
	local radius = wide * 0.27
	return {
		wide = wide,
		high = high,
		base = "field",
		inks = {
			field = ink(222, 104, 30),
			low = ink(176, 66, 26),
			body = ink(52, 22, 26),
			shine = ink(255, 214, 130),
			steam = ink(255, 190, 96),
		},
		at = function(x: number, y: number): string?
			local dx, dy = x - cx, y - base
			if dy >= 0 and dy < radius * 1.5 then
				local half = radius * math.sqrt(math.max(0, 1 - ((dy - radius * 0.62) / (radius * 1.05)) ^ 2))
				if math.abs(dx) <= half then
					return if dx < -half * 0.5 and dx > -half * 0.8 and dy > 2 then "shine" else "body"
				end
				-- Spout
				if
					dx > 0
					and dy > radius * 0.5
					and math.abs(dx - half - (dy - radius * 0.5) * 0.6) < 1.6
					and dy < radius * 1.3
				then
					return "body"
				end
			end
			local lid = radius * 1.7
			if dy >= radius * 1.5 and dy < lid and math.abs(dx) < 2 then
				return "body"
			end
			local hoop = math.sqrt(dx * dx + (dy - radius * 1.45) ^ 2)
			if dy > radius * 1.4 and hoop > radius * 0.75 and hoop < radius * 0.98 then
				return "body"
			end
			local curl = cx + wide * 0.36 + math.floor(2.2 * math.sin(y * 0.55))
			if y > base + radius * 1.6 and y < high * 0.82 and math.abs(x - curl) < 1 then
				return "steam"
			end
			return if y < base - 1 or y / high < ordered(x, y) * 0.42 then "low" else "field"
		end,
	}
end

return Art
